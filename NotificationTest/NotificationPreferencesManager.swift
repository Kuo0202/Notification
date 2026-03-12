//
//  NotificationPreferencesManager.swift
//  NotificationTest
//
//  Created by TYK on 2024/8/29.
//

import Foundation
import UserNotifications

class NotificationPreferencesManager {
    static let shared = NotificationPreferencesManager()
    private let defaults = UserDefaults.standard
    
    private init() {}
    
    private let billingNotificationKey = "receiveBillingNotifications"
    private let marketingNotificationKey = "receiveMarketingNotifications"
    private let fidoNotificationKey = "receiveFidoNotifications"
    
    func saveBillingNotificationPreference(_ enabled: Bool) {
        UserDefaults.standard.set(enabled, forKey: billingNotificationKey)
    }
    
    func saveMarketingNotificationPreference(_ enabled: Bool) {
        UserDefaults.standard.set(enabled, forKey: marketingNotificationKey)
    }
    
    func saveFidoNotificationPreference(_ enabled: Bool) {
        UserDefaults.standard.set(enabled, forKey: fidoNotificationKey)
    }
    
    func getBillingNotificationPreference() -> Bool {
        return UserDefaults.standard.bool(forKey: billingNotificationKey)
    }
    
    func getMarketingNotificationPreference() -> Bool {
        return UserDefaults.standard.bool(forKey: marketingNotificationKey)
    }
    
    func getFidoNotificationPreference() -> Bool {
        return UserDefaults.standard.bool(forKey: fidoNotificationKey)
    }
    
    func shouldShowNotification(type: PushType) -> Bool {
        
        switch type {
        case .billing:
            return getBillingNotificationPreference()
        case .marketing:
            return getMarketingNotificationPreference()
        case .fido:
            return getMarketingNotificationPreference()
        }
    }
}
