//
//  NormalNotification.swift
//  NotificationTest
//
//  Created by TYK on 2024/8/28.
//

import Foundation

struct NormalNotification: Codable {
    struct APS: Codable {
        struct Alert: Codable {
            let title: String
            let subtitle: String?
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
}
