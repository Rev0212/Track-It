import Foundation
import CoreData
import UserNotifications

struct NotificationService {
    func requestAuthorization() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound]) { _, _ in }
    }

    func applyPreferences(_ prefs: ReminderPreferences, userId: UUID, in context: NSManagedObjectContext) {
        if prefs.dailyEnabled {
            scheduleDailyReminder(userId: userId, hour: prefs.dailyHour, minute: prefs.dailyMinute)
        } else {
            cancelDailyReminder(userId: userId)
        }

        if prefs.smartEnabled {
            scheduleSmartReminderIfNeeded(userId: userId, in: context)
        } else {
            cancelSmartReminder(userId: userId)
        }

        if prefs.weeklySummaryEnabled {
            scheduleWeeklySummaryIfNeeded(userId: userId, in: context)
        } else {
            cancelWeeklySummary(userId: userId)
        }
    }

    func scheduleDailyReminder(userId: UUID, hour: Int = 20, minute: Int = 0) {
        let center = UNUserNotificationCenter.current()
        let content = UNMutableNotificationContent()
        content.title = "Track your spending"
        content.body = "Log today's expenses to keep your insights accurate."
        content.sound = .default

        var dateComponents = DateComponents()
        dateComponents.hour = hour
        dateComponents.minute = minute

        let trigger = UNCalendarNotificationTrigger(dateMatching: dateComponents, repeats: true)
        let request = UNNotificationRequest(
            identifier: notificationId(kind: .daily, userId: userId),
            content: content,
            trigger: trigger
        )
        center.add(request)
    }

    func cancelDailyReminder(userId: UUID) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [notificationId(kind: .daily, userId: userId)])
    }

    func scheduleSmartReminderIfNeeded(userId: UUID, in context: NSManagedObjectContext) {
        cancelSmartReminder(userId: userId)

        let totalToday = (try? DataRepository.totalSpentToday(userId: userId, in: context)) ?? 0
        guard totalToday == 0 else { return }

        let calendar = Calendar.current
        let now = Date()
        guard let target = calendar.date(bySettingHour: 21, minute: 0, second: 0, of: now), target > now else {
            return
        }

        let content = UNMutableNotificationContent()
        content.title = "No expense logged today"
        content.body = "Quickly log your spending to keep your reports accurate."
        content.sound = .default

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: target.timeIntervalSince(now), repeats: false)
        let request = UNNotificationRequest(
            identifier: notificationId(kind: .smart, userId: userId),
            content: content,
            trigger: trigger
        )

        UNUserNotificationCenter.current().add(request)
    }

    func cancelSmartReminder(userId: UUID) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [notificationId(kind: .smart, userId: userId)])
    }

    func scheduleWeeklySummaryIfNeeded(userId: UUID, in context: NSManagedObjectContext) {
        cancelWeeklySummary(userId: userId)

        let expenses = (try? DataRepository.fetchExpenses(userId: userId, in: context)) ?? []
        let calendar = Calendar.current
        let now = Date()
        guard let sevenDaysAgo = calendar.date(byAdding: .day, value: -7, to: now) else { return }

        let recent = expenses.filter { $0.date >= sevenDaysAgo }
        let total = recent.reduce(0) { $0 + $1.amount }
        let grouped = Dictionary(grouping: recent, by: { $0.categoryRaw })
        let topCategoryRaw = grouped
            .map { ($0.key, $0.value.reduce(0) { $0 + $1.amount }) }
            .sorted { $0.1 > $1.1 }
            .first?.0
        let topCategoryName = topCategoryRaw.map { CategoryCatalog.displayName(for: $0, profileId: userId) } ?? "-"

        let content = UNMutableNotificationContent()
        content.title = "Weekly spending summary"
        if total > 0 {
            let currency = total.formatted(.currency(code: Locale.current.currency?.identifier ?? "INR"))
            content.body = "You spent \(currency) this week. Top category: \(topCategoryName)."
        } else {
            content.body = "No expenses logged this week yet."
        }
        content.sound = .default

        guard let nextSunday = nextWeekday(1, hour: 20, minute: 0, from: now) else { return }
        let interval = max(1, nextSunday.timeIntervalSince(now))
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        let request = UNNotificationRequest(
            identifier: notificationId(kind: .weeklySummary, userId: userId),
            content: content,
            trigger: trigger
        )
        UNUserNotificationCenter.current().add(request)
    }

    func cancelWeeklySummary(userId: UUID) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [notificationId(kind: .weeklySummary, userId: userId)])
    }

    private func nextWeekday(_ weekday: Int, hour: Int, minute: Int, from date: Date) -> Date? {
        var components = DateComponents()
        components.weekday = weekday
        components.hour = hour
        components.minute = minute

        return Calendar.current.nextDate(
            after: date,
            matching: components,
            matchingPolicy: .nextTime,
            direction: .forward
        )
    }

    private enum ReminderKind {
        case daily
        case smart
        case weeklySummary
    }

    private func notificationId(kind: ReminderKind, userId: UUID) -> String {
        switch kind {
        case .daily:
            return "daily-reminder-\(userId.uuidString)"
        case .smart:
            return "smart-reminder-\(userId.uuidString)"
        case .weeklySummary:
            return "weekly-summary-\(userId.uuidString)"
        }
    }
}
