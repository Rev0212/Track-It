import Foundation
import SwiftUI

enum CategoryCatalog {
    private static let customCategoryPrefix = "custom:"

    static func allOptions(for profileId: UUID?, userDefaults: UserDefaults = .standard) -> [CategoryOption] {
        builtInOptions() + customOptions(for: profileId, userDefaults: userDefaults)
    }

    static func builtInOptions() -> [CategoryOption] {
        ExpenseCategory.allCases.map {
            CategoryOption(
                rawValue: $0.rawValue,
                displayName: $0.displayName,
                systemImage: $0.symbolName,
                isBuiltIn: true
            )
        }
    }

    static func customOptions(for profileId: UUID?, userDefaults: UserDefaults = .standard) -> [CategoryOption] {
        guard let profileId else { return [] }
        let map = loadCustomCategoryMap(profileId: profileId, userDefaults: userDefaults)

        return map
            .map { raw, name in
                CategoryOption(rawValue: raw, displayName: name, systemImage: "tag.fill", isBuiltIn: false)
            }
            .sorted { $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending }
    }

    static func addCustomCategory(name: String, for profileId: UUID, userDefaults: UserDefaults = .standard) throws {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw CategoryCatalogError.emptyName
        }

        if ExpenseCategory.allCases.contains(where: { $0.displayName.caseInsensitiveCompare(trimmed) == .orderedSame }) {
            throw CategoryCatalogError.alreadyExists
        }

        var existing = loadCustomCategoryMap(profileId: profileId, userDefaults: userDefaults)
        if existing.values.contains(where: { $0.caseInsensitiveCompare(trimmed) == .orderedSame }) {
            throw CategoryCatalogError.alreadyExists
        }

        let raw = customCategoryPrefix + slugify(trimmed)
        existing[raw] = trimmed
        userDefaults.set(existing, forKey: storageKey(for: profileId))
    }

    static func removeCustomCategory(rawValue: String, for profileId: UUID, userDefaults: UserDefaults = .standard) {
        var existing = loadCustomCategoryMap(profileId: profileId, userDefaults: userDefaults)
        existing.removeValue(forKey: rawValue)
        userDefaults.set(existing, forKey: storageKey(for: profileId))
    }

    static func displayName(for rawValue: String, profileId: UUID?, userDefaults: UserDefaults = .standard) -> String {
        if let builtIn = ExpenseCategory(rawValue: rawValue) {
            return builtIn.displayName
        }

        guard let profileId else { return "Other" }
        let map = loadCustomCategoryMap(profileId: profileId, userDefaults: userDefaults)
        return map[rawValue] ?? "Other"
    }

    static func symbolName(for rawValue: String) -> String {
        if let builtIn = ExpenseCategory(rawValue: rawValue) {
            return builtIn.symbolName
        }
        return "tag.fill"
    }

    static func tintColor(for rawValue: String) -> Color {
        if let builtIn = ExpenseCategory(rawValue: rawValue) {
            return builtIn.tintColor
        }
        return .brown
    }

    private static func loadCustomCategoryMap(profileId: UUID, userDefaults: UserDefaults) -> [String: String] {
        userDefaults.dictionary(forKey: storageKey(for: profileId)) as? [String: String] ?? [:]
    }

    private static func storageKey(for profileId: UUID) -> String {
        "customCategories_\(profileId.uuidString)"
    }

    private static func slugify(_ value: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(.whitespacesAndNewlines)
        let stripped = value
            .lowercased()
            .components(separatedBy: allowed.inverted)
            .joined(separator: " ")

        let words = stripped
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }

        return words.joined(separator: "_")
    }
}

enum CategoryCatalogError: LocalizedError {
    case emptyName
    case alreadyExists

    var errorDescription: String? {
        switch self {
        case .emptyName:
            return "Category name cannot be empty."
        case .alreadyExists:
            return "Category already exists."
        }
    }
}