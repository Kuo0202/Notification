//
//  NotificationUserInfo.swift
//  NotificationTest
//
//  Created by TYK on 2024/11/27.
//

import Foundation

// MARK: - Main Notification Model
struct NotificationUserInfo: Codable, CustomStringConvertible {
    let pushType: String
    let fidoidActivate: String
    let googleSenderId: String
    let googleCAE: String
    let gcmFid: String
    let directUrl: String
    let messageId: String
    let gcmMessageId: String
    let aps: APSContent
    
    // Custom coding keys to match the userInfo dictionary keys
    enum CodingKeys: String, CodingKey {
        case pushType = "push_type"
        case fidoidActivate = "fidoid_activate"
        case googleSenderId = "google.c.sender.id"
        case googleCAE = "google.c.a.e"
        case gcmFid = "google.c.fid"
        case directUrl = "direct_url"
        case messageId = "msg_id"
        case gcmMessageId = "gcm.message_id"
        case aps
    }
    
    // MARK: - Custom Initializer for Dictionary
    init(from userInfo: [AnyHashable: Any]) throws {
        let data = try JSONSerialization.data(withJSONObject: userInfo, options: [])
        self = try JSONDecoder().decode(NotificationUserInfo.self, from: data)
    }
    
    var isFidoActivated: Bool {
            return fidoidActivate.lowercased() == "true"
        }
    
    var description: String {
        """
        📱 Notification Data:
        ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
        🔵 Basic Info:
        • Push Type: \(pushType)
        • Message ID: \(messageId)
        • Direct URL: \(directUrl)
        • FIDO Activate: \(fidoidActivate) (Bool: \(isFidoActivated))
        
        🔵 FCM Info:
        • GCM Message ID: \(gcmMessageId)
        • Google Sender ID: \(googleSenderId)
        • GCM FID: \(gcmFid)
        • Google C.A.E: \(googleCAE)
        
        🔵 Alert Content:
        • Title: \(aps.alert.title)
        • Subtitle: \(aps.alert.subtitle ?? "NULL")
        • Body: \(aps.alert.body)
        • Badge: \(aps.badge ?? 0)
        ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
        """
    }
}

// MARK: - APS Content
struct APSContent: Codable {
    let alert: AlertContent
    let badge: Int?
}

// MARK: - Alert Content
struct AlertContent: Codable {
    let title: String
    let body: String
    let subtitle: String?
}

// MARK: - Helper Extensions
extension NotificationUserInfo {
    static func parse(from userInfo: [AnyHashable: Any]) throws -> NotificationUserInfo {
        return try NotificationUserInfo(from: userInfo)
    }
    
    func printAllData() {
        print(self.description)
    }
}

// MARK: - Error Handling
enum NotificationError: Error {
    case invalidUserInfo
    case decodingError(Error)
}

// MARK: - JSON Decoding Extension
extension JSONDecoder {
    func decode<T: Decodable>(_ type: T.Type, from dictionary: [AnyHashable: Any]) throws -> T {
        let data = try JSONSerialization.data(withJSONObject: dictionary)
        return try decode(type, from: data)
    }
}
