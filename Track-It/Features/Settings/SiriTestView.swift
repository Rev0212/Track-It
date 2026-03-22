import CoreData
import SwiftUI

struct SiriTestView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.managedObjectContext) private var viewContext

    @State private var sampleAmount: String = "250"
    @State private var sampleDescription: String = "coffee"
    @State private var sampleCategory: ExpenseCategory = .foodDining
    @State private var todaySpendResult: String = "-"
    @State private var statusMessage: String?

    var body: some View {
        Form {
            Section("Log Expense Intent Test") {
                TextField("Amount", text: $sampleAmount)
                    .keyboardType(.decimalPad)

                TextField("Description", text: $sampleDescription)

                Picker("Category", selection: $sampleCategory) {
                    ForEach(ExpenseCategory.allCases) { category in
                        Text(category.displayName).tag(category)
                    }
                }

                Button("Run Log Expense") {
                    runLogExpenseTest()
                }
            }

            Section("Today's Spend Intent Test") {
                HStack {
                    Text("Current total")
                    Spacer()
                    Text(todaySpendResult)
                        .foregroundStyle(.secondary)
                }

                Button("Run Today's Spend") {
                    runTodaySpendTest()
                }
            }

            Section("Open Quick Log Intent Test") {
                Button("Run Open Quick Log") {
                    QuickLogBridge.requestOpenQuickLog()
                    statusMessage = "Quick Log request sent. Switch to Home if it is not already visible."
                }
            }

            if let statusMessage {
                Section("Result") {
                    Text(statusMessage)
                        .font(.subheadline)
                }
            }
        }
        .navigationTitle("Siri Test")
    }

    private func runLogExpenseTest() {
        guard let userId = appState.activeProfileId else {
            statusMessage = "No active profile. Select or create one first."
            return
        }

        guard let amount = Double(sampleAmount), amount > 0 else {
            statusMessage = "Enter a valid amount greater than 0."
            return
        }

        let description = sampleDescription.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalDescription = description.isEmpty ? "Siri test expense" : description

        do {
            try DataRepository.addExpense(
                userId: userId,
                amount: amount,
                descriptionText: finalDescription,
                category: sampleCategory,
                date: .now,
                in: viewContext
            )
            statusMessage = "Logged \(amount.formatted(.number.precision(.fractionLength(0...2)))) for \(finalDescription)."
            runTodaySpendTest()
        } catch {
            statusMessage = "Failed to log expense: \(error.localizedDescription)"
        }
    }

    private func runTodaySpendTest() {
        guard let userId = appState.activeProfileId else {
            todaySpendResult = "No active profile"
            statusMessage = "No active profile. Select or create one first."
            return
        }

        do {
            let total = try DataRepository.totalSpentToday(userId: userId, in: viewContext)
            let currencyCode = Locale.current.currency?.identifier ?? "INR"
            todaySpendResult = total.formatted(.currency(code: currencyCode))
            statusMessage = "Fetched today's spend successfully."
        } catch {
            todaySpendResult = "Error"
            statusMessage = "Failed to fetch today's spend: \(error.localizedDescription)"
        }
    }
}