import CoreData
import SwiftUI

struct BudgetManagerView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.managedObjectContext) private var viewContext

    @State private var budgets: [BudgetModel] = []
    @State private var statuses: [BudgetStatusModel] = []
    @State private var selectedPeriod: BudgetPeriod = .monthly
    @State private var selectedCategoryRaw: String = "__overall__"
    @State private var limitAmountText: String = ""
    @State private var errorMessage: String?

    private var categoryOptions: [CategoryOption] {
        CategoryCatalog.allOptions(for: appState.activeProfileId)
    }

    var body: some View {
        List {
            Section("Create / Update Budget") {
                Picker("Period", selection: $selectedPeriod) {
                    ForEach(BudgetPeriod.allCases) { period in
                        Text(period.title).tag(period)
                    }
                }
                .pickerStyle(.segmented)

                Picker("Category", selection: $selectedCategoryRaw) {
                    Text("Overall").tag("__overall__")
                    ForEach(categoryOptions) { option in
                        Text(option.displayName).tag(option.rawValue)
                    }
                }

                TextField("Limit amount", text: $limitAmountText)
                    .keyboardType(.decimalPad)

                Button("Save Budget") {
                    saveBudget()
                }

                if let errorMessage {
                    Text(errorMessage)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }

            Section("Current Budgets") {
                if statuses.isEmpty {
                    Text("No budgets yet. Add one above.")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(statuses) { status in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text(budgetTitle(status.budget))
                                    .font(.headline)
                                Spacer()
                                Text(status.budget.periodRaw.capitalized)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }

                            HStack {
                                Text("Spent: \(status.spent, format: .currency(code: Locale.current.currency?.identifier ?? "INR"))")
                                Spacer()
                                Text("Limit: \(status.budget.limitAmount, format: .currency(code: Locale.current.currency?.identifier ?? "INR"))")
                            }
                            .font(.subheadline)

                            ProgressView(value: status.progress)
                                .tint(status.isExceeded ? .red : .blue)

                            if status.isExceeded {
                                Text("Over budget")
                                    .font(.caption)
                                    .foregroundStyle(.red)
                            } else {
                                Text("Remaining: \(status.remaining, format: .currency(code: Locale.current.currency?.identifier ?? "INR"))")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .swipeActions {
                            Button(role: .destructive) {
                                deleteBudget(status.budget)
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Budget Manager")
        .onAppear(perform: loadBudgets)
        .onChange(of: appState.activeProfileId) { _, _ in
            loadBudgets()
        }
    }

    private func budgetTitle(_ budget: BudgetModel) -> String {
        guard let categoryRaw = budget.categoryRaw else { return "Overall Budget" }
        return CategoryCatalog.displayName(for: categoryRaw, profileId: appState.activeProfileId)
    }

    private func saveBudget() {
        guard let userId = appState.activeProfileId else { return }
        guard let limitAmount = Double(limitAmountText), limitAmount > 0 else {
            errorMessage = "Enter a valid limit amount."
            return
        }

        let categoryRaw = selectedCategoryRaw == "__overall__" ? nil : selectedCategoryRaw

        do {
            try DataRepository.upsertBudget(
                userId: userId,
                categoryRaw: categoryRaw,
                limitAmount: limitAmount,
                periodRaw: selectedPeriod.rawValue,
                in: viewContext
            )
            limitAmountText = ""
            errorMessage = nil
            loadBudgets()
        } catch {
            errorMessage = "Unable to save budget."
        }
    }

    private func deleteBudget(_ budget: BudgetModel) {
        do {
            try DataRepository.deleteBudget(budgetId: budget.id, in: viewContext)
            loadBudgets()
        } catch {
            errorMessage = "Unable to delete budget."
        }
    }

    private func loadBudgets() {
        guard let userId = appState.activeProfileId else {
            budgets = []
            statuses = []
            return
        }

        budgets = (try? DataRepository.fetchBudgets(userId: userId, in: viewContext)) ?? []
        statuses = (try? DataRepository.budgetStatuses(userId: userId, in: viewContext)) ?? []
    }
}