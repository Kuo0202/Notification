//
//  SilentNotification.swift
//  NotificationTest
//
//  Created by TYK on 2024/8/28.
//

import Foundation

enum PushType: String, Codable {
    case billing = "Billing"
    case marketing = "Marketing"
    case fido = "FIDO"
}

struct APNSilentNotification: Codable {
    struct aps: Codable {
        let contentAvailable: Int

        enum CodingKeys: String, CodingKey {
            case contentAvailable = "content-available"
        }
    }

    struct alert: Codable {
        let title: String
        let subtitle: String?
        let body: String
    }

    let aps: aps
    let alert: alert
    let type: PushType
    let time: String
}
