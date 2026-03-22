import Foundation

struct InsightsService {
    func monthlyInsight(for expenses: [ExpenseModel], referenceDate: Date = .now) -> String {
        guard !expenses.isEmpty else {
            return "Add a few expenses and we will generate smart spending insights."
        }

        let calendar = Calendar.current
        let currentMonth = expenses.filter { calendar.isDate($0.date, equalTo: referenceDate, toGranularity: .month) }
        guard !currentMonth.isEmpty else {
            return "No expenses this month yet. Keep logging to unlock trends."
        }

        let categoryTotals = Dictionary(grouping: currentMonth, by: { $0.category })
            .mapValues { $0.reduce(0) { $0 + $1.amount } }

        let monthTotal = currentMonth.reduce(0) { $0 + $1.amount }

        if let topCategory = categoryTotals.max(by: { $0.value < $1.value }) {
            let share = (topCategory.value / max(monthTotal, 1)) * 100
            if share >= 35 {
                return "\(topCategory.key.displayName) is your highest spend category at \(Int(share))% this month."
            }
        }

        if let previousMonthDate = calendar.date(byAdding: .month, value: -1, to: referenceDate) {
            let previousMonth = expenses.filter { calendar.isDate($0.date, equalTo: previousMonthDate, toGranularity: .month) }
            let previousTotal = previousMonth.reduce(0) { $0 + $1.amount }

            if previousTotal > 0 {
                let delta = ((monthTotal - previousTotal) / previousTotal) * 100
                if abs(delta) >= 15 {
                    let direction = delta > 0 ? "up" : "down"
                    return "Your monthly spending is \(Int(abs(delta)))% \(direction) compared to last month."
                }
            }
        }

        return "Your spending pattern is stable this month. Keep consistent logging for deeper insights."
    }
}
