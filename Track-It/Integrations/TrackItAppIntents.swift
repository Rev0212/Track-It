import AppIntents
import CoreData
import Foundation

enum IntentExpenseCategory: String, AppEnum {
    case foodDining
    case fruits
    case transport
    case shopping
    case health
    case entertainment
    case billsUtilities
    case education
    case travel
    case other

    static var typeDisplayRepresentation: TypeDisplayRepresentation {
        "Expense Category"
    }

    static var caseDisplayRepresentations: [IntentExpenseCategory: DisplayRepresentation] {
        [
            .foodDining: "Food & Dining",
            .fruits: "Fruits",
            .transport: "Transport",
            .shopping: "Shopping",
            .health: "Health",
            .entertainment: "Entertainment",
            .billsUtilities: "Bills & Utilities",
            .education: "Education",
            .travel: "Travel",
            .other: "Other"
        ]
    }

    var appCategory: ExpenseCategory {
        ExpenseCategory(rawValue: rawValue) ?? .other
    }
}

struct LogExpenseIntent: AppIntent {
    static var title: LocalizedStringResource = "Log Expense"
    static var description = IntentDescription("Log an expense using Siri.")

    @Parameter(title: "Amount")
    var amount: Double

    @Parameter(title: "Description")
    var descriptionText: String

    @Parameter(title: "Category")
    var category: IntentExpenseCategory

    static var parameterSummary: some ParameterSummary {
        Summary("Log \(\.$amount) for \(\.$descriptionText) under \(\.$category)")
    }

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let context = try await IntentDataStore.makeContext()
        guard let profileId = IntentDataStore.activeProfileId() else {
            return .result(dialog: "Please open Track-It and create or select a profile first.")
        }

        try DataRepository.addExpense(
            userId: profileId,
            amount: amount,
            descriptionText: descriptionText,
            category: category.appCategory,
            date: .now,
            in: context
        )

        return .result(dialog: "Logged \(amount, format: .number) for \(descriptionText).")
    }
}

struct OpenQuickLogIntent: AppIntent {
    static var title: LocalizedStringResource = "Open Quick Log"
    static var openAppWhenRun: Bool = true

    func perform() async throws -> some IntentResult & ProvidesDialog {
        QuickLogBridge.requestOpenQuickLog()
        return .result(dialog: "Opening quick log.")
    }
}

struct TodaySpendIntent: AppIntent {
    static var title: LocalizedStringResource = "Get Today's Spend"

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let context = try await IntentDataStore.makeContext()
        guard let profileId = IntentDataStore.activeProfileId() else {
            return .result(dialog: "Please open Track-It and select a profile first.")
        }

        let total = try DataRepository.totalSpentToday(userId: profileId, in: context)
        let currencyCode = Locale.current.currency?.identifier ?? "INR"
        let formatted = total.formatted(.currency(code: currencyCode))

        return .result(dialog: "You spent \(formatted) today.")
    }
}

struct TrackItShortcutsProvider: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: LogExpenseIntent(),
            phrases: [
                "Log expense in \(.applicationName)",
                "Add spending in \(.applicationName)"
            ],
            shortTitle: "Log Expense",
            systemImageName: "plus.circle.fill"
        )

        AppShortcut(
            intent: TodaySpendIntent(),
            phrases: [
                "How much did I spend today in \(.applicationName)",
                "Today's spending in \(.applicationName)"
            ],
            shortTitle: "Today's Spend",
            systemImageName: "chart.bar.fill"
        )

        AppShortcut(
            intent: OpenQuickLogIntent(),
            phrases: [
                "Open quick log in \(.applicationName)",
                "Add expense quickly in \(.applicationName)"
            ],
            shortTitle: "Quick Log",
            systemImageName: "mic.circle.fill"
        )
    }
}

enum IntentDataStore {
    private static let cloudKitContainerIdentifier = "iCloud.com.revanth.Track-It"

    static func activeProfileId() -> UUID? {
        guard let raw = UserDefaults.standard.string(forKey: "activeProfileId") else { return nil }
        return UUID(uuidString: raw)
    }

    static func makeContext() async throws -> NSManagedObjectContext {
        let container = NSPersistentCloudKitContainer(name: "Track_It")

        if let storeDescription = container.persistentStoreDescriptions.first {
            storeDescription.cloudKitContainerOptions = NSPersistentCloudKitContainerOptions(containerIdentifier: cloudKitContainerIdentifier)
            storeDescription.setOption(true as NSNumber, forKey: NSPersistentHistoryTrackingKey)
            storeDescription.setOption(true as NSNumber, forKey: NSPersistentStoreRemoteChangeNotificationPostOptionKey)
        }

        return try await withCheckedThrowingContinuation { continuation in
            container.loadPersistentStores { _, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }

                container.viewContext.automaticallyMergesChangesFromParent = true
                container.viewContext.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
                continuation.resume(returning: container.viewContext)
            }
        }
    }
}
