import Foundation

struct ReminderPreferences: Codable {
    var dailyEnabled: Bool
    var smartEnabled: Bool
    var weeklySummaryEnabled: Bool
    var dailyHour: Int
    var dailyMinute: Int

    static let `default` = ReminderPreferences(
        dailyEnabled: false,
        smartEnabled: false,
        weeklySummaryEnabled: false,
        dailyHour: 20,
        dailyMinute: 0
    )
}

struct ReminderPreferencesStore {
    private static let prefix = "reminderPrefs_"

    static func load(for userId: UUID, userDefaults: UserDefaults = .standard) -> ReminderPreferences {
        let key = prefix + userId.uuidString
        guard
            let data = userDefaults.data(forKey: key),
            let decoded = try? JSONDecoder().decode(ReminderPreferences.self, from: data)
        else {
            return .default
        }

        return decoded
    }

    static func save(_ prefs: ReminderPreferences, for userId: UUID, userDefaults: UserDefaults = .standard) {
        let key = prefix + userId.uuidString
        if let data = try? JSONEncoder().encode(prefs) {
            userDefaults.set(data, forKey: key)
        }
    }
}