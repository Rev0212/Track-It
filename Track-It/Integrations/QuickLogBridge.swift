import Foundation

enum QuickLogBridge {
    static let notificationName = Notification.Name("openQuickLogRequestedNotification")

    static func requestOpenQuickLog(userDefaults: UserDefaults = .standard) {
        userDefaults.set(true, forKey: "openQuickLogRequested")
        NotificationCenter.default.post(name: notificationName, object: nil)
    }
}