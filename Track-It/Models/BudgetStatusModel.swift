import Foundation

struct BudgetStatusModel: Identifiable {
    let budget: BudgetModel
    let spent: Double

    var id: UUID { budget.id }

    var remaining: Double {
        max(0, budget.limitAmount - spent)
    }

    var isExceeded: Bool {
        spent > budget.limitAmount
    }

    var progress: Double {
        guard budget.limitAmount > 0 else { return 0 }
        return min(1.5, spent / budget.limitAmount)
    }
}