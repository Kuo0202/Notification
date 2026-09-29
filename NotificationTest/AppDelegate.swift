//
//  AppDelegate.swift
//  NotificationTest
//
//  Created by TYK on 2024/8/28.
//

import Firebase
import FirebaseAuth
import FirebaseDatabase
import FirebaseMessaging
import OSLog
import UIKit
import UserNotifications

@main
class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?

    private let logger = Logger()
    // Firebase must be configured before this reference is created.
    private lazy var deviceRegistrationReference = Database.database().reference(withPath: "notificationTestDevices")

    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        FirebaseApp.configure()
        Messaging.messaging().delegate = self

        // The delegate normally receives this value, but explicitly reading it
        // also restores the currently valid token after an app relaunch.
        Messaging.messaging().token { [weak self] token, error in
            if let error {
                self?.logger.error("Unable to read existing FCM token: \(error.localizedDescription)")
                return
            }

            if let token {
                TokenHelper.shared.fcmToken = token
                self?.syncDeviceRegistration(fcmToken: token)
            }
        }

        UNUserNotificationCenter.current().delegate = self
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge, .providesAppNotificationSettings,]) { [self] granted, _ in
            if granted {
                DispatchQueue.main.async {
                    application.registerForRemoteNotifications()
                }
            } else {
                logger.log("User did not grant permission for notifications")
            }
        }

        //
        let timerCategory = UNNotificationCategory(identifier: "TIMER", actions: [], intentIdentifiers: [], options: [.customDismissAction])

        UNUserNotificationCenter.current().setNotificationCategories([timerCategory])

        return true
    }

    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        let tokenParts = deviceToken.map { data in String(format: "%02.2hhx", data) }
        let token = tokenParts.joined()
        logger.log("Device Token : \(token)")

        TokenHelper.shared.apnsToken = token

        Messaging.messaging().apnsToken = deviceToken
    }

    // 其他方法...
    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        print("Failed to register for remote notifications: \(error)")
    }

    private func syncDeviceRegistration(fcmToken: String) {
        if let user = Auth.auth().currentUser {
            writeDeviceRegistration(fcmToken: fcmToken, userID: user.uid)
            return
        }

        Auth.auth().signInAnonymously { [weak self] result, error in
            if let error {
                self?.logger.error("Unable to anonymously authenticate the test device: \(error.localizedDescription)")
                return
            }

            guard let userID = result?.user.uid else { return }
            self?.writeDeviceRegistration(fcmToken: fcmToken, userID: userID)
        }
    }

    private func writeDeviceRegistration(fcmToken: String, userID: String) {
        let bundleVersion = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "unknown"
        let buildNumber = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "unknown"
        let registration: [String: Any] = [
            "fcmToken": fcmToken,
            "platform": "ios",
            "deviceName": UIDevice.current.name,
            "model": UIDevice.current.model,
            "appVersion": "\(bundleVersion) (\(buildNumber))",
            "updatedAt": ServerValue.timestamp(),
        ]

        deviceRegistrationReference.child(userID).setValue(registration) { [weak self] error, _ in
            if let error {
                self?.logger.error("Unable to register the test device: \(error.localizedDescription)")
            } else {
                self?.logger.info("Registered the test device with Firebase Realtime Database")
            }
        }
    }
}

extension AppDelegate: MessagingDelegate {
    func messaging(_ messaging: Messaging, didReceiveRegistrationToken fcmToken: String?) {
        if let token = fcmToken {
            TokenHelper.shared.fcmToken = token
            logger.info("FCM registration token was refreshed")
            syncDeviceRegistration(fcmToken: token)
        }
    }
}

extension AppDelegate: UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication, didReceiveRemoteNotification userInfo: [AnyHashable: Any], fetchCompletionHandler completionHandler: @escaping (UIBackgroundFetchResult) -> Void) {
        print("Background or silent notification received: \(userInfo)")

        Messaging.messaging().appDidReceiveMessage(userInfo)

        guard shouldShowNotification(userInfo: userInfo) else {
            print("")
            completionHandler(.noData)
            return
        }

        // 處理靜默推播
        if let aps = userInfo["aps"] as? [String: Any],
           let contentAvailable = aps["content-available"] as? Int,
           contentAvailable == 1
        {
            handleSilentPush(userInfo: userInfo)
        }

        completionHandler(.newData)
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void)
    {
        let userInfo = notification.request.content.userInfo
        print("Foreground notification received: \(userInfo)")

        Messaging.messaging().appDidReceiveMessage(userInfo)

        // Foreground test notifications open their raw payload immediately.
        showPayloadInspector(userInfo: userInfo)

        completionHandler([.sound, .list, .badge, .banner])
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler completionHandler: @escaping () -> Void) {
        let userInfo = response.notification.request.content.userInfo
        print("Notification clicked with data: \(userInfo)")

        Messaging.messaging().appDidReceiveMessage(userInfo)

        handleNotification(userInfo: userInfo)
        completionHandler()
    }

    private func handleSilentPush(userInfo: [AnyHashable: Any]) {
        let content = UNMutableNotificationContent()
//        content.title = userInfo["title"] as? String ?? "我做出來的靜默推播"
        if let aps = userInfo["aps"] as? [String: Any],
           let alert = aps["alert"] as? [String: Any],
           let title = alert["title"] as? String
        {
            content.title = "本地靜默推播 標題：" + title
        } else {
            content.title = "本地靜默推播"
        }

        content.subtitle = userInfo["subtitle"] as? String ?? ""
        content.body = userInfo["body"] as? String ?? ""
        if let type = userInfo["type"] as? String {
            let typeName = type == "billing" ? "帳務" : "行銷"
            content.body += " (是\(typeName)類型)"
        }
        content.userInfo = userInfo

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 3, repeats: false)
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: trigger)

        UNUserNotificationCenter.current().add(request, withCompletionHandler: nil)
    }

    private func handleNotification(userInfo: [AnyHashable: Any]) {
        if shouldShowNotification(userInfo: userInfo) {
            showPayloadInspector(userInfo: userInfo)
        } else {
            print("通知被阻擋：", userInfo)
        }
    }

    private func showPayloadInspector(userInfo: [AnyHashable: Any]) {
        DispatchQueue.main.async { [weak self] in
            guard let mainViewController = self?.mainViewController() else { return }

            // Avoid stacking a second page when a foreground banner is tapped.
            guard mainViewController.presentedViewController == nil else { return }
            mainViewController.handlePush(userInfo: userInfo)
        }
    }

    private func mainViewController() -> MainViewController? {
        findMainViewController(in: activeWindow?.rootViewController)
    }

    private var activeWindow: UIWindow? {
        if let window {
            return window
        }

        return UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first(where: \.isKeyWindow)
    }

    private func findMainViewController(in viewController: UIViewController?) -> MainViewController? {
        if let mainViewController = viewController as? MainViewController {
            return mainViewController
        }
        if let navigationController = viewController as? UINavigationController {
            return navigationController.viewControllers.compactMap { findMainViewController(in: $0) }.first
        }
        if let tabBarController = viewController as? UITabBarController {
            return tabBarController.viewControllers?.compactMap { findMainViewController(in: $0) }.first
        }
        return nil
    }

    private func shouldShowNotification(userInfo: [AnyHashable: Any]) -> Bool {
        guard let type = userInfo["type"] as? String, let pushType = PushType(rawValue: type) else {
            return true
        }

        logger.info("shouldShowNotification \(NotificationPreferencesManager.shared.shouldShowNotification(type: pushType))")

        return NotificationPreferencesManager.shared.shouldShowNotification(type: pushType)
    }

    func topMostViewController() -> UIViewController? {
        var topController: UIViewController? = activeWindow?.rootViewController
        while topController?.presentedViewController != nil {
            topController = topController?.presentedViewController
        }
        return topController
    }
}
