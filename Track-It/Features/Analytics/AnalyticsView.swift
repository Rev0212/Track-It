import Charts
import CoreData
import SwiftUI

struct AnalyticsView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.managedObjectContext) private var viewContext
    @State private var expenses: [ExpenseModel] = []
    @State private var animateCharts: Bool = false
    @State private var insightText: String = ""
    private let insightsService = InsightsService()
    private let aiInsightsService = AppleIntelligenceInsightsService()

    private struct DailySpendPoint: Identifiable {
        let id = UUID()
        let date: Date
        let amount: Double
    }

    private var categoryTotals: [(String, Double)] {
        let grouped = Dictionary(grouping: expenses, by: { $0.categoryRaw })
        return grouped
            .map { ($0.key, $0.value.reduce(0) { $0 + $1.amount }) }
            .sorted { $0.1 > $1.1 }
    }

    private var dailyPoints: [DailySpendPoint] {
        let grouped = Dictionary(grouping: expenses) { expense in
            Calendar.current.startOfDay(for: expense.date)
        }

        return grouped
            .map { DailySpendPoint(date: $0.key, amount: $0.value.reduce(0) { $0 + $1.amount }) }
            .sorted { $0.date < $1.date }
            .suffix(14)
            .map { $0 }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    if dailyPoints.isEmpty {
                        ContentUnavailableView("No analytics data yet", systemImage: "chart.xyaxis.line", description: Text("Add a few expenses to unlock trends."))
                    } else {
                        Text(insightText)
                            .font(.subheadline)
                            .foregroundStyle(.primary)
                            .padding(UITheme.cardPadding)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color(.secondarySystemBackground))
                            .clipShape(RoundedRectangle(cornerRadius: UITheme.cornerRadius, style: .continuous))

                        VStack(alignment: .leading, spacing: 8) {
                            Text("Daily Spend (Last 14 Days)")
                                .font(.headline)

                            Chart(dailyPoints) { point in
                                BarMark(
                                    x: .value("Day", point.date, unit: .day),
                                    y: .value("Amount", animateCharts ? point.amount : 0)
                                )
                                .foregroundStyle(Color.blue.gradient)
                                .cornerRadius(5)
                            }
                            .frame(height: 220)
                            .animation(.spring(response: 0.55, dampingFraction: 0.82), value: animateCharts)
                        }
                        .padding(UITheme.cardPadding)
                        .background(.thinMaterial)
                        .clipShape(RoundedRectangle(cornerRadius: UITheme.cornerRadius, style: .continuous))

                        VStack(alignment: .leading, spacing: 8) {
                            Text("Top Categories")
                                .font(.headline)

                            Chart {
                                ForEach(Array(categoryTotals.prefix(6)), id: \.0) { categoryRaw, amount in
                                    BarMark(
                                        x: .value("Amount", animateCharts ? amount : 0),
                                        y: .value("Category", CategoryCatalog.displayName(for: categoryRaw, profileId: appState.activeProfileId))
                                    )
                                    .foregroundStyle(CategoryCatalog.tintColor(for: categoryRaw))
                                    .annotation(position: .trailing) {
                                        Text(amount, format: .currency(code: Locale.current.currency?.identifier ?? "INR"))
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                            }
                            .frame(height: 280)
                            .animation(.easeInOut(duration: 0.6), value: animateCharts)
                        }
                        .padding(UITheme.cardPadding)
                        .background(Color(.secondarySystemBackground))
                        .clipShape(RoundedRectangle(cornerRadius: UITheme.cornerRadius, style: .continuous))
                    }
                }
                .padding(16)
            }
            .navigationTitle("Analytics")
            .onAppear {
                load()
                animateCharts = false
                withAnimation(.spring(response: 0.6, dampingFraction: 0.82).delay(0.1)) {
                    animateCharts = true
                }
                Task { await refreshInsights() }
            }
            .onChange(of: appState.activeProfileId) { _, _ in
                load()
                animateCharts = false
                withAnimation(.easeInOut(duration: 0.5)) {
                    animateCharts = true
                }
                Task { await refreshInsights() }
            }
        }
    }

    private func load() {
        guard let userId = appState.activeProfileId else {
            expenses = []
            insightText = "Add a few expenses and we will generate smart spending insights."
            return
        }

        expenses = (try? DataRepository.fetchExpenses(userId: userId, in: viewContext)) ?? []
    }

    private func refreshInsights() async {
        if let aiSummary = await aiInsightsService.monthlyInsightIfAvailable(for: expenses), !aiSummary.isEmpty {
            insightText = aiSummary
            return
        }

        insightText = insightsService.monthlyInsight(for: expenses)
    }
}
