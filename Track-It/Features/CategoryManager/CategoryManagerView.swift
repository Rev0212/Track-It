import CoreData
import SwiftUI

struct CategoryManagerView: View {
    private enum ManagerMode: String, CaseIterable, Identifiable {
        case mapper = "Mapper"
        case categoryAddition = "Category Addition"

        var id: String { rawValue }
    }

    @EnvironmentObject private var appState: AppState
    @Environment(\.managedObjectContext) private var viewContext

    @State private var mappings: [CategoryMappingModel] = []
    @State private var categoryOptions: [CategoryOption] = []
    @State private var selectedCategoryRaw: String = ExpenseCategory.other.rawValue
    @State private var keywordInput: String = ""
    @State private var newCategoryName: String = ""
    @State private var errorText: String?
    @State private var showingResetConfirmation = false
    @State private var mode: ManagerMode = .mapper

    private var groupedMappings: [String: [CategoryMappingModel]] {
        Dictionary(grouping: mappings, by: { $0.categoryRaw })
    }

    private var customCategoryOptions: [CategoryOption] {
        categoryOptions.filter { !$0.isBuiltIn }
    }

    var body: some View {
        List {
            Section {
                Picker("Category Manager Mode", selection: $mode) {
                    ForEach(ManagerMode.allCases) { current in
                        Text(current.rawValue).tag(current)
                    }
                }
                .pickerStyle(.segmented)
            }

            if mode == .mapper {
                Section("Add Mapping") {
                    TextField("Keyword (e.g. ramen)", text: $keywordInput)
                        .textInputAutocapitalization(.never)

                    Picker("Category", selection: $selectedCategoryRaw) {
                        ForEach(categoryOptions) { category in
                            Label(category.displayName, systemImage: category.systemImage)
                                .tag(category.rawValue)
                        }
                    }

                    Button("Save Mapping") {
                        addMapping()
                    }

                    if let errorText {
                        Text(errorText)
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                }

                Section("Custom Rules") {
                    if mappings.isEmpty {
                        Text("No mappings yet. Add one above or reset to defaults.")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(groupedMappings.keys.sorted(), id: \.self) { categoryRaw in
                            if let list = groupedMappings[categoryRaw], !list.isEmpty {
                                DisclosureGroup {
                                    ForEach(list) { mapping in
                                        HStack {
                                            Text(mapping.keyword)
                                                .font(.subheadline)
                                            Spacer()
                                            Picker("Category", selection: Binding(
                                                get: { mapping.categoryRaw },
                                                set: { newCategoryRaw in
                                                    updateMapping(mapping, categoryRaw: newCategoryRaw)
                                                }
                                            )) {
                                                ForEach(categoryOptions) { option in
                                                    Text(option.displayName).tag(option.rawValue)
                                                }
                                            }
                                            .pickerStyle(.menu)
                                        }
                                        .swipeActions {
                                            Button(role: .destructive) {
                                                deleteMapping(mapping)
                                            } label: {
                                                Label("Delete", systemImage: "trash")
                                            }
                                        }
                                    }
                                } label: {
                                    Label(
                                        CategoryCatalog.displayName(for: categoryRaw, profileId: appState.activeProfileId),
                                        systemImage: CategoryCatalog.symbolName(for: categoryRaw)
                                    )
                                }
                            }
                        }
                    }
                }

                Section {
                    Button("Reset to Defaults", role: .destructive) {
                        showingResetConfirmation = true
                    }
                }
            } else {
                Section("Add Category") {
                    TextField("Category name (e.g. Pets)", text: $newCategoryName)

                    Button("Create Category") {
                        addCategory()
                    }

                    Text("New categories appear in Add Expense and Mapper pickers.")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    if let errorText {
                        Text(errorText)
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                }

                Section("Custom Categories") {
                    if customCategoryOptions.isEmpty {
                        Text("No custom categories yet.")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(customCategoryOptions) { category in
                            Label(category.displayName, systemImage: category.systemImage)
                                .swipeActions {
                                    Button(role: .destructive) {
                                        removeCategory(category)
                                    } label: {
                                        Label("Delete", systemImage: "trash")
                                    }
                                }
                        }
                    }
                }
            }

        }
        .navigationTitle("Category Manager")
        .alert("Reset category rules?", isPresented: $showingResetConfirmation) {
            Button("Cancel", role: .cancel) {}
            Button("Reset", role: .destructive) {
                resetToDefaults()
            }
        } message: {
            Text("Custom rules will be replaced with default mappings.")
        }
        .onAppear(perform: loadData)
    }

    private func loadData() {
        guard let userId = appState.activeProfileId else {
            mappings = []
            categoryOptions = CategoryCatalog.builtInOptions()
            return
        }

        mappings = (try? DataRepository.fetchCategoryMappings(userId: userId, in: viewContext)) ?? []
        categoryOptions = CategoryCatalog.allOptions(for: userId)

        if !categoryOptions.contains(where: { $0.rawValue == selectedCategoryRaw }) {
            selectedCategoryRaw = ExpenseCategory.other.rawValue
        }
    }

    private func addCategory() {
        guard let userId = appState.activeProfileId else { return }

        do {
            try CategoryCatalog.addCustomCategory(name: newCategoryName, for: userId)
            newCategoryName = ""
            errorText = nil
            loadData()
        } catch {
            errorText = error.localizedDescription
        }
    }

    private func removeCategory(_ category: CategoryOption) {
        guard let userId = appState.activeProfileId else { return }

        do {
            CategoryCatalog.removeCustomCategory(rawValue: category.rawValue, for: userId)
            try DataRepository.deleteCategoryMappings(for: category.rawValue, userId: userId, in: viewContext)
            errorText = nil
            loadData()
        } catch {
            errorText = "Unable to remove category."
        }
    }

    private func addMapping() {
        guard let userId = appState.activeProfileId else { return }
        let normalized = DataRepository.normalizeKeyword(keywordInput)

        guard !normalized.isEmpty else {
            errorText = "Keyword cannot be empty"
            return
        }

        if mappings.contains(where: { $0.keyword == normalized }) {
            errorText = "This keyword is already mapped."
            return
        }

        do {
            try DataRepository.upsertCategoryMapping(
                keyword: normalized,
                categoryRaw: selectedCategoryRaw,
                userId: userId,
                in: viewContext
            )
            keywordInput = ""
            errorText = nil
            loadData()
        } catch {
            errorText = "Unable to save mapping."
        }
    }

    private func deleteMapping(_ mapping: CategoryMappingModel) {
        do {
            try DataRepository.deleteCategoryMapping(mappingId: mapping.id, in: viewContext)
            loadData()
        } catch {
            errorText = "Unable to delete mapping."
        }
    }

    private func updateMapping(_ mapping: CategoryMappingModel, categoryRaw: String) {
        guard let userId = appState.activeProfileId else { return }
        do {
            try DataRepository.upsertCategoryMapping(
                keyword: mapping.keyword,
                categoryRaw: categoryRaw,
                userId: userId,
                in: viewContext
            )
            loadData()
        } catch {
            errorText = "Unable to update mapping."
        }
    }

    private func resetToDefaults() {
        guard let userId = appState.activeProfileId else { return }

        do {
            try DataRepository.resetCategoryMappingsToDefaults(userId: userId, in: viewContext)
            errorText = nil
            loadData()
        } catch {
            errorText = "Unable to reset mappings."
        }
    }
}
