import Foundation

struct ExpenseModel: Identifiable, Equatable {
    let id: UUID
    let userId: UUID
    var amount: Double
    var descriptionText: String
    var categoryRaw: String
    var date: Date
    let createdAt: Date
    var updatedAt: Date

    var category: ExpenseCategory {
        ExpenseCategory(rawValue: categoryRaw) ?? .other
    }
}
