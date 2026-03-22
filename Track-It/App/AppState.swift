import Foundation
import Combine

@MainActor
final class AppState: ObservableObject {
    @Published var hasCompletedOnboarding: Bool
    @Published var activeProfileName: String
    @Published var activeProfileId: UUID?
    @Published var allowsFlexibleCategories: Bool

    private enum Keys {
        static let hasCompletedOnboarding = "hasCompletedOnboarding"
        static let activeProfileName = "activeProfileName"
        static let activeProfileId = "activeProfileId"
        static let allowsFlexibleCategories = "allowsFlexibleCategories"
    }

    init(userDefaults: UserDefaults = .standard) {
        let completed = userDefaults.bool(forKey: Keys.hasCompletedOnboarding)
        let name = userDefaults.string(forKey: Keys.activeProfileName) ?? ""
        let activeIdRaw = userDefaults.string(forKey: Keys.activeProfileId)
        let hasFlexibilitySetting = userDefaults.object(forKey: Keys.allowsFlexibleCategories) != nil
        let flexibility = hasFlexibilitySetting ? userDefaults.bool(forKey: Keys.allowsFlexibleCategories) : true

        hasCompletedOnboarding = completed
        activeProfileName = name
        activeProfileId = activeIdRaw.flatMap(UUID.init(uuidString:))
        allowsFlexibleCategories = flexibility
    }

    func completeOnboarding(name: String, profileId: UUID, userDefaults: UserDefaults = .standard) {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else { return }

        activeProfileName = trimmedName
        activeProfileId = profileId
        hasCompletedOnboarding = true

        userDefaults.set(true, forKey: Keys.hasCompletedOnboarding)
        userDefaults.set(trimmedName, forKey: Keys.activeProfileName)
        userDefaults.set(profileId.uuidString, forKey: Keys.activeProfileId)
    }

    func switchProfile(to profile: ProfileModel, userDefaults: UserDefaults = .standard) {
        activeProfileName = profile.name
        activeProfileId = profile.id

        userDefaults.set(profile.name, forKey: Keys.activeProfileName)
        userDefaults.set(profile.id.uuidString, forKey: Keys.activeProfileId)
    }

    func updateCategoryMode(allowsFlexibleCategories: Bool, userDefaults: UserDefaults = .standard) {
        self.allowsFlexibleCategories = allowsFlexibleCategories
        userDefaults.set(allowsFlexibleCategories, forKey: Keys.allowsFlexibleCategories)
    }

    func logout(userDefaults: UserDefaults = .standard) {
        hasCompletedOnboarding = false
        activeProfileName = ""
        activeProfileId = nil
        allowsFlexibleCategories = true

        userDefaults.set(false, forKey: Keys.hasCompletedOnboarding)
        userDefaults.removeObject(forKey: Keys.activeProfileName)
        userDefaults.removeObject(forKey: Keys.activeProfileId)
        userDefaults.removeObject(forKey: Keys.allowsFlexibleCategories)
    }
}
