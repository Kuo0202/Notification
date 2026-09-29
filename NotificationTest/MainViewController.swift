//
//  MainViewController.swift
//  NotificationTest
//
//  Created by TYK on 2024/8/28.
//

import FirebaseMessaging
import Gifu
import UIKit
import UserNotifications

class MainViewController: UIViewController {
    @IBOutlet var shareButton: UIButton!
    @IBOutlet var billingSwitch: UISwitch!
    @IBOutlet var marketingSwitch: UISwitch!
    @IBOutlet var fidoSwitch: UISwitch!
    @IBOutlet var displayTokenButton: UIButton!
    @IBOutlet var imageVIew: GIFImageView!
    @IBOutlet var deleteFCMTokenButton: UIButton!
    @IBOutlet var createFCMTokenButton: UIButton!
    @IBOutlet var systemNotificationSwitch: UISwitch!

    private lazy var testExpandButton: UIButton = {
        let button = UIButton(type: .system)
        button.translatesAutoresizingMaskIntoConstraints = false
        if #available(iOS 15.0, *) {
            var config = UIButton.Configuration.filled()
            config.title = "測試展開"
            config.baseForegroundColor = .white
            config.baseBackgroundColor = .systemBlue
            config.cornerStyle = .medium
            config.contentInsets = NSDirectionalEdgeInsets(top: 10, leading: 14, bottom: 10, trailing: 14)
            button.configuration = config
        } else {
            button.setTitle("測試展開", for: .normal)
            button.setTitleColor(.white, for: .normal)
            button.backgroundColor = .systemBlue
            button.layer.cornerRadius = 10
            button.contentEdgeInsets = UIEdgeInsets(top: 10, left: 14, bottom: 10, right: 14)
        }
        button.addTarget(self, action: #selector(handleTestExpandTapped), for: .touchUpInside)
        return button
    }()

    override func viewDidLoad() {
        super.viewDidLoad()
        //
        if #available(iOS 26.0, *) {
            displayTokenButton.configuration = .glass()
            createFCMTokenButton.configuration = .prominentGlass()
            deleteFCMTokenButton.configuration = .prominentClearGlass()
            shareButton.configuration = .clearGlass()
        }

        //
        billingSwitch.isOn = NotificationPreferencesManager.shared.getBillingNotificationPreference()
        marketingSwitch.isOn = NotificationPreferencesManager.shared.getMarketingNotificationPreference()

        fidoSwitch.isOn = NotificationPreferencesManager.shared.getFidoNotificationPreference()

        //
        billingSwitch.addTarget(self, action: #selector(billingSwitchChanged), for: .valueChanged)
        marketingSwitch.addTarget(self, action: #selector(marketingSwitchChanged), for: .valueChanged)
        fidoSwitch.addTarget(self, action: #selector(fidoSwitchChanged), for: .valueChanged)

        //
        let center = UNUserNotificationCenter.current()

        center.getNotificationSettings { settings in
            
            print("authorizationStatus:", settings.authorizationStatus.rawValue) // .authorized=2, .provisional=3
            print("alertSetting:", settings.alertSetting.rawValue) // 1=enabled, 2=disabled
            print("soundSetting:", settings.soundSetting.rawValue) // 1=enabled, 2=disabled
            print("lockScreenSetting:", settings.lockScreenSetting.rawValue) // 1=enabled, 2=disabled
            print("notificationCenterSetting:", settings.notificationCenterSetting.rawValue)
            print("alertStyle:", settings.alertStyle.rawValue) // iOS 14+ 橫幅樣式

            DispatchQueue.main.async {
                if settings.authorizationStatus == .authorized {
                    self.systemNotificationSwitch.isOn = true
                    print("Push notification is enabled")
                } else {
                    self.systemNotificationSwitch.isOn = false
                    print("Push notification is not enabled")

                    let alertController = UIAlertController(
                        title: "您目前無法接收通知",
                        message: "請開啟通知權限。",
                        preferredStyle: .alert)
                    let settingAction = UIAlertAction(
                        title: "前往設定",
                        style: .destructive,
                        handler: {
                            (_: UIAlertAction!) in
                            if let appSettingsURL = URL(string: UIApplication.openSettingsURLString) {
                                if UIApplication.shared.canOpenURL(appSettingsURL) {
                                    UIApplication.shared.open(appSettingsURL, options: [:], completionHandler: nil)
                                }
                            }
                        })
                    let okAction = UIAlertAction(
                        title: "取消",
                        style: .default,
                        handler: {
                            (_: UIAlertAction!) in
                            // well....
                        })
                    alertController.addAction(okAction)
                    alertController.addAction(settingAction)
                    self.present(alertController, animated: true) {}
                }
            }
        }

        imageVIew.animate(withGIFNamed: "gif3", loopBlock: {})
        setupTestExpandButton()
    }

    @objc func billingSwitchChanged() {
        NotificationPreferencesManager.shared.saveBillingNotificationPreference(billingSwitch.isOn)
    }

    @objc func marketingSwitchChanged() {
        NotificationPreferencesManager.shared.saveMarketingNotificationPreference(marketingSwitch.isOn)
    }

    @objc func fidoSwitchChanged() {
        NotificationPreferencesManager.shared.saveFidoNotificationPreference(fidoSwitch.isOn)
    }

    @IBAction func shareButtonTapped(_ sender: Any) {
        sharePDFAndImage(
            pdfName: "notification",
            imageName: "01")
    }
    
    @IBAction func scanButtonTapped(_ sender: Any) {
        let container = QRCodeFeatureDemoViewController()
        container.modalPresentationStyle = .fullScreen
        present(container, animated: false)
    }

    private func setupTestExpandButton() {
        view.addSubview(testExpandButton)
        NSLayoutConstraint.activate([
            testExpandButton.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -16),
            testExpandButton.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -20)
        ])
    }

    @objc private func handleTestExpandTapped() {
        let scanner = QRScannerViewController()
        scanner.delegate = self
        scanner.modalPresentationStyle = .fullScreen
        present(scanner, animated: true)
    }
    

    @IBAction func showFCMToken(_ sender: Any) {
        TokenHelper.shared.presentTokenSheet(from: self)
    }

    @IBAction func createFCMToken(_ sender: Any) {
        Messaging.messaging().token { newToken, error in
            if let newToken = newToken {
                print("建立新token: \(newToken)")
                TokenHelper.shared.fcmToken = newToken
            }

            if let error = error {
                print("建立新token失敗: \(error.localizedDescription)")
            }
        }
    }

    @IBAction func deleteFCMToken(_ sender: Any) {
        Messaging.messaging().deleteToken { error in
            if let error = error {
                print("刪除失敗: \(error.localizedDescription)")
            } else {
                print("成功刪除 FCM token")
            }
        }
    }
}

extension MainViewController: QRScannerViewControllerDelegate {
    func qrScannerDidCancel() {
        print("QRScanner closed")
    }

    func qrScanner(didScanCode code: String) {
        print("QRScanner scanned: \(code)")
    }
}

// MARK: - Share

extension MainViewController {
    func sharePDFAndImage(pdfName: String, imageName: String) {
        var itemsToShare: [Any] = []

        // 準備 PDF
        if let pdfURL = Bundle.main.url(forResource: pdfName, withExtension: "pdf"),
           FileManager.default.fileExists(atPath: pdfURL.path)
        {
            itemsToShare.append(pdfURL)
        } else {
            print("PDF 檔案不存在")
        }

        // 準備圖片
        if let imageURL = Bundle.main.url(forResource: imageName, withExtension: "png"),
           FileManager.default.fileExists(atPath: imageURL.path)
        {
            itemsToShare.append(imageURL)
        } else if let imageURL = Bundle.main.url(forResource: imageName, withExtension: "png"),
                  FileManager.default.fileExists(atPath: imageURL.path)
        {
            itemsToShare.append(imageURL)
        } else {
            print("圖片檔案不存在")
        }

        // 確認是否有檔案可以分享
        guard !itemsToShare.isEmpty else {
            print("沒有可分享的檔案")
            return
        }

        let activityViewController = UIActivityViewController(
            activityItems: itemsToShare,
            applicationActivities: nil)

        // 設定分享完成的回調
        activityViewController.completionWithItemsHandler = { _, completed, _, error in
            if let error = error {
                print("分享時發生錯誤: \(error.localizedDescription)")
                return
            }

            if completed {
                print("分享成功")
            }
        }

        // iPad 的 popover 設定
        if let popover = activityViewController.popoverPresentationController {
            popover.sourceView = shareButton
            popover.sourceRect = shareButton.bounds
            popover.permittedArrowDirections = .any
        }

        present(activityViewController, animated: true)
    }
}

// MARK: - Notification

extension MainViewController {
    func showNotificationDetail(with firebaseNotification: FirebaseNotification) {
        let storyboard = UIStoryboard(name: "Main", bundle: nil)
        guard let notificationVC = storyboard.instantiateViewController(withIdentifier: "NotificationViewController") as? NotificationViewController else {
            return
        }

        // 傳遞推播資訊
        notificationVC.notificationTitle = firebaseNotification.aps.alert.title
        notificationVC.notificationSubtitle = firebaseNotification.aps.alert.body
        notificationVC.notificationType = firebaseNotification.type == .billing ? "帳戶通知" : "優惠通知"

        // 以 present 方式顯示 NotificationViewController
        present(notificationVC, animated: true, completion: nil)
    }

    func showNotificationDetail(with silentNotification: APNSilentNotification) {
        let storyboard = UIStoryboard(name: "Main", bundle: nil)
        guard let notificationVC = storyboard.instantiateViewController(withIdentifier: "NotificationViewController") as? NotificationViewController else {
            return
        }

        // 傳遞推播資訊
        notificationVC.notificationTitle = silentNotification.alert.title
        notificationVC.notificationSubtitle = silentNotification.alert.subtitle ?? "" + "\n" + silentNotification.alert.body
        notificationVC.notificationType = silentNotification.type == .billing ? "帳戶通知" : "優惠通知"

        // 以 present 方式顯示 NotificationViewController
        present(notificationVC, animated: true, completion: nil)
    }

    func showNotificationDetail(with normalNotification: NormalNotification) {
        let storyboard = UIStoryboard(name: "Main", bundle: nil)
        guard let notificationVC = storyboard.instantiateViewController(withIdentifier: "NotificationViewController") as? NotificationViewController else {
            return
        }

        // 傳遞推播資訊
        notificationVC.notificationTitle = normalNotification.aps.alert.title
        notificationVC.notificationSubtitle = normalNotification.aps.alert.subtitle ?? "" + "\n" + normalNotification.aps.alert.body
        notificationVC.notificationType = normalNotification.type == .billing ? "帳戶通知" : "優惠通知"

        // 以 present 方式顯示 NotificationViewController
        present(notificationVC, animated: true, completion: nil)
    }

    //
    func handlePush(userInfo: [AnyHashable: Any]) {
        let detailVC = NotificationDetailViewController(userInfo: userInfo)
        let navController = UINavigationController(rootViewController: detailVC)
        present(navController, animated: true)
    }

    // 處理接收到的推播
    func handleReceivedNotification(userInfo: [AnyHashable: Any]) {
        let decoder = JSONDecoder()

        // MARK: - Firebase Notification

        do {
            let data = try JSONSerialization.data(withJSONObject: userInfo, options: [])

            let notification = try decoder.decode(NormalNotification.self, from: data)

            showNotificationDetail(with: notification)

            return
        } catch let decodingError as DecodingError {
            // 處理解碼錯誤
            print("decodingError \(decodingError)")
            handleDecodingError(decodingError)
        } catch {
            print("Failed to decode normal notification data: \(error)")
        }

        // MARK: - APN Notification

        /*

         // 檢查是否為靜默推播
         if let aps = userInfo["aps"] as? [String : AnyHashable],
          let contentAvailable = aps["content-available"] as? Int,
          contentAvailable == 1 {
             // 這是一個靜默推播，嘗試解碼為 SilentNotification
             do {
                 let data = try JSONSerialization.data(withJSONObject: userInfo, options: [])
                 let silentNotification = try decoder.decode(APNSilentNotification.self, from: data)
                 showNotificationDetail(with: silentNotification)
                 return
             } catch let decodingError as DecodingError {
                 // 處理解碼錯誤
                 handleDecodingError(decodingError)
             } catch {
                 print("Failed to decode silent notification data: \(error)")
             }

         } else {
             // 不是靜默推播，嘗試解碼為 NormalNotification
             do {
                 let data = try JSONSerialization.data(withJSONObject: userInfo, options: [])
                 let normalNotification = try decoder.decode(NormalNotification.self, from: data)
                 showNotificationDetail(with: normalNotification)
                 return
             } catch let decodingError as DecodingError {
                 // 處理解碼錯誤
                 handleDecodingError(decodingError)
             } catch {
                 print("Failed to decode normal notification data: \(error)")
             }
         }

         */
    }

    func handleDecodingError(_ decodingError: DecodingError) {
        switch decodingError {
        case .typeMismatch(let type, let context):
            print("Type mismatch error: \(type), context: \(context)")
        case .valueNotFound(let value, let context):
            print("Value not found error: \(value), context: \(context)")
        case .keyNotFound(let key, let context):
            print("Key not found error: \(key), context: \(context)")
        case .dataCorrupted(let context):
            print("Data corrupted error: \(context)")
        default:
            print("Unknown decoding error: \(decodingError)")
        }
    }
}
