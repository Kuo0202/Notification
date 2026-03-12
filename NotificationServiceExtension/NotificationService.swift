//
//  NotificationService.swift
//  NotificationServiceExtension
//
//  Created by TYK on 2025/1/20.
//

import UserNotifications

class NotificationService: UNNotificationServiceExtension {
    var contentHandler: ((UNNotificationContent) -> Void)?
    var bestAttemptContent: UNMutableNotificationContent?

    override func didReceive(_ request: UNNotificationRequest, withContentHandler contentHandler: @escaping (UNNotificationContent) -> Void) {
        self.contentHandler = contentHandler
        bestAttemptContent = (request.content.mutableCopy() as? UNMutableNotificationContent)
        
        print(bestAttemptContent)
        // Modify the notification content here...
        
        if let bestAttemptContent = bestAttemptContent {
            let userInfo = request.content.userInfo
            print("完整推播內容：\(userInfo)")
                        
            if let sid = userInfo["sid"] as? String, sid != "C121400174" {
                bestAttemptContent.title = "我是修改過的TITLE  不是本人"
                bestAttemptContent.subtitle = "我是修改過的SUBTITLE  不是本人"
                bestAttemptContent.body = "我是修改過的BODY  不是本人"
            } else {
                bestAttemptContent.title = "我是修改過的TITLE  \(bestAttemptContent.title)"
                bestAttemptContent.subtitle = "我是修改過的SUBTITLE  \(bestAttemptContent.subtitle)"
                bestAttemptContent.body = "我是修改過的BODY  \(bestAttemptContent.body)"
            }
            
            contentHandler(bestAttemptContent)
        }
    }
    
    override func serviceExtensionTimeWillExpire() {
        // Called just before the extension will be terminated by the system.
        // Use this as an opportunity to deliver your "best attempt" at modified content, otherwise the original push payload will be used.
        if let contentHandler = contentHandler, let bestAttemptContent = bestAttemptContent {
            print(bestAttemptContent)
            
            contentHandler(bestAttemptContent)
        }
    }
}
