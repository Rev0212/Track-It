import CoreData
import SwiftUI
import UIKit

struct DashboardView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.managedObjectContext) private var viewContext
    @State private var showingAddExpense: Bool = false
    @State private var selectedPeriod: DashboardPeriod = .month
    @State private var expenses: [ExpenseModel] = []
    @State private var budgetStatuses: [BudgetStatusModel] = []
    @State private var animateCards: Bool = false
    private let cloudAvailability = SyncStatusService.cloudAvailability()
    private let notificationService = NotificationService()

    private var filteredExpenses: [ExpenseModel] {
        let calendar = Calendar.current
        let now = Date()

        return expenses.filter { expense in
            switch selectedPeriod {
            case .day:
                return calendar.isDate(expense.date, inSameDayAs: now)
            case .week:
                return calendar.isDate(expense.date, equalTo: now, toGranularity: .weekOfYear)
            case .month:
                return calendar.isDate(expense.date, equalTo: now, toGranularity: .month)
            case .quarter:
                guard
                    let currentQuarter = calendar.dateInterval(of: .quarter, for: now),
                    currentQuarter.contains(expense.date)
                else { return false }
                return true
            }
        }
    }

    private var total: Double {
        filteredExpenses.reduce(0) { $0 + $1.amount }
    }

    private var topCategories: [(String, Double)] {
        let grouped = Dictionary(grouping: filteredExpenses, by: { $0.categoryRaw })
        return grouped
            .map { ($0.key, $0.value.reduce(0) { $0 + $1.amount }) }
            .sorted { $0.1 > $1.1 }
    }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottomTrailing) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Hi, \(appState.activeProfileName)")
                                .font(.title.bold())
                            Text(Date.now, format: .dateTime.weekday(.wide).day().month(.wide))
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }

                        Picker("Period", selection: $selectedPeriod) {
                            ForEach(DashboardPeriod.allCases) { period in
                                Text(period.title).tag(period)
                            }
                        }
                        .pickerStyle(.segmented)

                        VStack(alignment: .leading, spacing: 8) {
                            Text("Total Spend")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            Text(total, format: .currency(code: Locale.current.currency?.identifier ?? "INR"))
                                .font(.system(size: 34, weight: .bold, design: .rounded))
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(UITheme.cardPadding)
                        .background(.thinMaterial)
                        .clipShape(RoundedRectangle(cornerRadius: UITheme.cornerRadius, style: .continuous))
                        .opacity(animateCards ? 1 : 0.8)
                        .scaleEffect(animateCards ? 1 : 0.98)

                        if let budgetAlert = budgetStatuses.first(where: { $0.isExceeded }) {
                            HStack(alignment: .top, spacing: 10) {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .foregroundStyle(.red)

                                VStack(alignment: .leading, spacing: 4) {
                                    Text("Budget Alert")
                                        .font(.subheadline.bold())
                                    Text("\(budgetTitle(for: budgetAlert)) exceeded by \((budgetAlert.spent - budgetAlert.budget.limitAmount), format: .currency(code: Locale.current.currency?.identifier ?? "INR")).")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }

                                Spacer()
                            }
                            .padding(UITheme.cardPadding)
                            .background(Color.red.opacity(0.08))
                            .clipShape(RoundedRectangle(cornerRadius: UITheme.cornerRadius, style: .continuous))
                        }

                        if !topCategories.isEmpty {
                            VStack(alignment: .leading, spacing: 10) {
                                Text("Category Breakdown")
                                    .font(.headline)

                                ForEach(Array(topCategories.prefix(5)), id: \.0) { categoryRaw, amount in
                                    let maxAmount = topCategories.first?.1 ?? 1
                                    VStack(alignment: .leading, spacing: 4) {
                                        HStack {
                                            Label(
                                                CategoryCatalog.displayName(for: categoryRaw, profileId: appState.activeProfileId),
                                                systemImage: CategoryCatalog.symbolName(for: categoryRaw)
                                            )
                                                .font(.subheadline)
                                            Spacer()
                                            Text(amount, format: .currency(code: Locale.current.currency?.identifier ?? "INR"))
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                        }

                                        GeometryReader { geometry in
                                            ZStack(alignment: .leading) {
                                                Capsule()
                                                    .fill(Color(.systemGray5))
                                                    .frame(height: 8)

                                                Capsule()
                                                    .fill(CategoryCatalog.tintColor(for: categoryRaw).gradient)
                                                    .frame(width: geometry.size.width * CGFloat(amount / max(maxAmount, 1)), height: 8)
                                            }
                                        }
                                        .frame(height: 8)
                                    }
                                }
                            }
                            .padding(UITheme.cardPadding)
                            .background(Color(.secondarySystemBackground))
                            .clipShape(RoundedRectangle(cornerRadius: UITheme.cornerRadius, style: .continuous))
                        }

                        VStack(alignment: .leading, spacing: 8) {
                            Text("Recent")
                                .font(.headline)

                            if filteredExpenses.isEmpty {
                                ContentUnavailableView("No expenses yet", systemImage: "tray", description: Text("Tap the + button to add your first expense."))
                                    .frame(maxWidth: .infinity)
                            } else {
                                ForEach(filteredExpenses.prefix(8)) { expense in
                                    NavigationLink {
                                        ExpenseDetailView(expense: expense) {
                                            loadExpenses()
                                        }
                                    } label: {
                                        ExpenseRow(expense: expense)
                                            .padding(10)
                                            .background(Color(.secondarySystemBackground))
                                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                    .padding(16)
                }

                Button {
                    showingAddExpense = true
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 22, weight: .bold))
                        .frame(width: 56, height: 56)
                        .background(Color.blue.gradient)
                        .foregroundStyle(.white)
                        .clipShape(Circle())
                        .shadow(color: .black.opacity(0.2), radius: 10, y: 6)
                }
                .padding(.trailing, 18)
                .padding(.bottom, 18)
            }
            .navigationTitle("Dashboard")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Label(
                        SyncStatusService.statusTitle(for: cloudAvailability),
                        systemImage: SyncStatusService.statusSymbol(for: cloudAvailability)
                    )
                    .font(.caption)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .background(SyncStatusService.statusColor(for: cloudAvailability).opacity(0.12))
                    .clipShape(Capsule())
                }
            }
            .sheet(isPresented: $showingAddExpense) {
                AddExpenseSheet { amount, description, categoryRaw, date in
                    guard let userId = appState.activeProfileId else { return }
                    do {
                        try DataRepository.addExpense(
                            userId: userId,
                            amount: amount,
                            descriptionText: description,
                            categoryRaw: categoryRaw,
                            date: date,
                            in: viewContext
                        )
                        loadExpenses()
                        loadBudgetStatuses()
                    } catch {
                        // save failure handled in future pass
                    }
                }
            }
            .onAppear {
                loadExpenses()
                loadBudgetStatuses()
                withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) {
                    animateCards = true
                }
                consumeQuickLogRequestIfNeeded()
                refreshReminderSchedulesIfNeeded()
            }
            .onChange(of: appState.activeProfileId) { _, _ in
                loadExpenses()
                loadBudgetStatuses()
                refreshReminderSchedulesIfNeeded()
            }
            .onChange(of: selectedPeriod) { _, _ in
                withAnimation(.easeInOut(duration: 0.25)) {
                    animateCards.toggle()
                    animateCards.toggle()
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.willEnterForegroundNotification)) { _ in
                consumeQuickLogRequestIfNeeded()
            }
            .onReceive(NotificationCenter.default.publisher(for: QuickLogBridge.notificationName)) { _ in
                consumeQuickLogRequestIfNeeded()
            }
        }
    }

    private func loadExpenses() {
        guard let userId = appState.activeProfileId else {
            expenses = []
            return
        }

        expenses = (try? DataRepository.fetchExpenses(userId: userId, in: viewContext)) ?? []
    }

    private func loadBudgetStatuses() {
        guard let userId = appState.activeProfileId else {
            budgetStatuses = []
            return
        }

        budgetStatuses = (try? DataRepository.budgetStatuses(userId: userId, in: viewContext)) ?? []
    }

    private func budgetTitle(for status: BudgetStatusModel) -> String {
        guard let categoryRaw = status.budget.categoryRaw else { return "Overall budget" }
        return CategoryCatalog.displayName(for: categoryRaw, profileId: appState.activeProfileId)
    }

    private func consumeQuickLogRequestIfNeeded() {
        let defaults = UserDefaults.standard
        let requested = defaults.bool(forKey: "openQuickLogRequested")
        guard requested else { return }
        defaults.set(false, forKey: "openQuickLogRequested")
        showingAddExpense = true
    }

    private func refreshReminderSchedulesIfNeeded() {
        guard let userId = appState.activeProfileId else { return }
        let prefs = ReminderPreferencesStore.load(for: userId)
        guard prefs.dailyEnabled || prefs.smartEnabled || prefs.weeklySummaryEnabled else { return }

        notificationService.applyPreferences(prefs, userId: userId, in: viewContext)
    }
}
