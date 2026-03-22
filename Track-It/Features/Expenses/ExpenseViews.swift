import CoreData
import SwiftUI

struct ExpenseRow: View {
    let expense: ExpenseModel

    var body: some View {
        HStack {
            Image(systemName: CategoryCatalog.symbolName(for: expense.categoryRaw))
                .foregroundStyle(CategoryCatalog.tintColor(for: expense.categoryRaw))
            VStack(alignment: .leading) {
                Text(expense.descriptionText)
                Text(expense.date, style: .date)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(expense.amount, format: .currency(code: Locale.current.currency?.identifier ?? "INR"))
        }
    }
}

struct ExpenseDetailView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.managedObjectContext) private var viewContext
    @Environment(\.dismiss) private var dismiss

    let expense: ExpenseModel
    let onSaved: () -> Void

    @State private var amountText: String
    @State private var descriptionText: String
    @State private var selectedCategoryRaw: String
    @State private var date: Date

    init(expense: ExpenseModel, onSaved: @escaping () -> Void) {
        self.expense = expense
        self.onSaved = onSaved
        _amountText = State(initialValue: String(format: "%.2f", expense.amount))
        _descriptionText = State(initialValue: expense.descriptionText)
        _selectedCategoryRaw = State(initialValue: expense.categoryRaw)
        _date = State(initialValue: expense.date)
    }

    private var categoryOptions: [CategoryOption] {
        CategoryCatalog.allOptions(for: appState.activeProfileId)
    }

    var body: some View {
        Form {
            Section("Amount") {
                TextField("0", text: $amountText)
                    .keyboardType(.decimalPad)
            }

            Section("Description") {
                TextField("Description", text: $descriptionText)
            }

            Section("Category") {
                Picker("Category", selection: $selectedCategoryRaw) {
                    ForEach(categoryOptions) { category in
                        Text(category.displayName).tag(category.rawValue)
                    }
                }
            }

            Section("Date") {
                DatePicker("Date", selection: $date, displayedComponents: .date)
            }

            Section {
                Button("Save") {
                    save()
                }

                Button("Delete", role: .destructive) {
                    delete()
                }
            }
        }
        .navigationTitle("Expense Detail")
    }

    private func save() {
        guard
            let amount = Double(amountText),
            amount > 0,
            let userId = appState.activeProfileId
        else {
            return
        }

        do {
            try DataRepository.updateExpense(
                expenseId: expense.id,
                amount: amount,
                descriptionText: descriptionText,
                categoryRaw: selectedCategoryRaw,
                date: date,
                userId: userId,
                in: viewContext
            )
            onSaved()
            dismiss()
        } catch {
            // no-op for now
        }
    }

    private func delete() {
        try? DataRepository.deleteExpense(expenseId: expense.id, in: viewContext)
        onSaved()
        dismiss()
    }
}
