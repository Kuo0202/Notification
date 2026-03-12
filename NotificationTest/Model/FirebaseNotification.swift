//
//  FirebaseNotification.swift
//  NotificationTest
//
//  Created by TYK on 2024/8/29.
//

import Foundation

public struct FirebaseNotification: Codable {
    struct APS: Codable {
        struct Alert: Codable {
            let title: String
            let body: String
        }
        
        let alert: Alert
        let badge: Int?
        let mutableContent: Int?
        
        enum CodingKeys: String, CodingKey {
            case alert
            case badge
            case mutableContent = "mutable-content"
        }
    }
    
    let aps: APS
    let type: PushType
    let time: String
    let contentAvailable: Bool?

    enum CodingKeys: String, CodingKey {
        case aps, type, time
        case contentAvailable = "content-available"
    }
}
