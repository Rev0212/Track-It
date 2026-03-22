import CoreData
import SwiftUI

struct HistoryView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.managedObjectContext) private var viewContext
    @State private var expenses: [ExpenseModel] = []
    @State private var searchText: String = ""
    @State private var shareItems: [Any] = []
    @State private var isShareSheetPresented: Bool = false
    @State private var exportErrorMessage: String?

    private var visibleExpenses: [ExpenseModel] {
        let trimmed = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return expenses }

        return expenses.filter {
            $0.descriptionText.localizedCaseInsensitiveContains(trimmed) ||
            CategoryCatalog.displayName(for: $0.categoryRaw, profileId: appState.activeProfileId)
                .localizedCaseInsensitiveContains(trimmed)
        }
    }

    var body: some View {
        NavigationStack {
            List {
                if visibleExpenses.isEmpty {
                    Text("Your expense history will appear here.")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(visibleExpenses) { expense in
                        NavigationLink {
                            ExpenseDetailView(expense: expense) {
                                load()
                            }
                        } label: {
                            ExpenseRow(expense: expense)
                        }
                    }
                    .onDelete(perform: delete)
                }
            }
            .navigationTitle("History")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button {
                            exportAsPDF()
                        } label: {
                            Label("Export PDF", systemImage: "doc.richtext")
                        }

                        Button {
                            exportAsExcelCSV()
                        } label: {
                            Label("Export Excel (.csv)", systemImage: "tablecells")
                        }
                    } label: {
                        Label("Export", systemImage: "square.and.arrow.up")
                    }
                }
            }
            .searchable(text: $searchText, prompt: "Search by description or category")
            .onAppear(perform: load)
            .onChange(of: appState.activeProfileId) { _, _ in load() }
            .sheet(isPresented: $isShareSheetPresented) {
                ShareSheet(activityItems: shareItems)
            }
            .alert("Export Failed", isPresented: exportErrorBinding) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(exportErrorMessage ?? "Something went wrong while creating the export file.")
            }
        }
    }

    private var exportErrorBinding: Binding<Bool> {
        Binding(
            get: { exportErrorMessage != nil },
            set: { newValue in
                if !newValue { exportErrorMessage = nil }
            }
        )
    }

    private func load() {
        guard let userId = appState.activeProfileId else {
            expenses = []
            return
        }
        expenses = (try? DataRepository.fetchExpenses(userId: userId, in: viewContext)) ?? []
    }

    private func delete(offsets: IndexSet) {
        for index in offsets {
            let expense = visibleExpenses[index]
            try? DataRepository.deleteExpense(expenseId: expense.id, in: viewContext)
        }
        load()
    }

    private func exportAsPDF() {
        guard !visibleExpenses.isEmpty else {
            exportErrorMessage = "No expenses available to export."
            return
        }

        do {
            let url = try ExportService.buildPDFFile(
                expenses: visibleExpenses,
                profileName: appState.activeProfileName,
                profileId: appState.activeProfileId
            )
            shareItems = [url]
            isShareSheetPresented = true
        } catch {
            exportErrorMessage = "Could not create PDF: \(error.localizedDescription)"
        }
    }

    private func exportAsExcelCSV() {
        guard !visibleExpenses.isEmpty else {
            exportErrorMessage = "No expenses available to export."
            return
        }

        do {
            let url = try ExportService.buildCSVFile(
                expenses: visibleExpenses,
                profileName: appState.activeProfileName,
                profileId: appState.activeProfileId
            )
            shareItems = [url]
            isShareSheetPresented = true
        } catch {
            exportErrorMessage = "Could not create CSV: \(error.localizedDescription)"
        }
    }
}
