import Foundation

struct AppleIntelligenceInsightsService {
    // Placeholder for Apple Intelligence-backed summarization integration.
    // This keeps the app architecture ready while gracefully falling back when unavailable.
    func monthlyInsightIfAvailable(for expenses: [ExpenseModel], referenceDate: Date = .now) async -> String? {
        guard !expenses.isEmpty else { return nil }

        if #available(iOS 18.0, *) {
            // Keep deterministic output for now; replace with Apple Intelligence APIs
            // when they are available in the app's deployment/runtime environment.
            let local = InsightsService().monthlyInsight(for: expenses, referenceDate: referenceDate)
            return "AI Summary: \(local)"
        }

        return nil
    }
}
