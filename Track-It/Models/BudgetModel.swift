import Foundation

struct BudgetModel: Identifiable, Equatable {
    let id: UUID
    let userId: UUID
    var categoryRaw: String?
    var limitAmount: Double
    var periodRaw: String
    var createdAt: Date = Date()

    init(
        id: UUID = UUID(),
        userId: UUID,
        categoryRaw: String? = nil,
        limitAmount: Double,
        periodRaw: String,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.userId = userId
        self.categoryRaw = categoryRaw
        self.limitAmount = limitAmount
        self.periodRaw = periodRaw
        self.createdAt = createdAt
    }
}
