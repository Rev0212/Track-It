import CoreData
import SwiftUI

struct ProfileManagerView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.managedObjectContext) private var viewContext
    @Environment(\.dismiss) private var dismiss

    let isOnboardingFlow: Bool
    let enablesDailyReminder: Bool

    @State private var profiles: [ProfileModel] = []
    @State private var newProfileName: String = ""
    @State private var errorText: String?
    @State private var allowsFlexibleCategories: Bool = true
    @State private var didInitializeCategoryMode = false
    private let notificationService = NotificationService()

    var body: some View {
        List {
            Section("Create Profile") {
                TextField("Profile name", text: $newProfileName)

                Picker("Category Setup", selection: $allowsFlexibleCategories) {
                    Text("App Categories").tag(false)
                    Text("Flexible").tag(true)
                }
                .pickerStyle(.segmented)

                Text("Flexible mode can auto-assign new intents like fruit names to Fruits.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Button("Create") {
                    createProfileAndMaybeCompleteOnboarding(selectAfterCreate: true)
                }
                .disabled(newProfileName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                if let errorText {
                    Text(errorText)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }

            Section("Existing Profiles") {
                if profiles.isEmpty {
                    Text("No profiles yet. Create one to continue.")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(profiles) { profile in
                        Button {
                            selectProfile(profile)
                        } label: {
                            HStack {
                                Text(profile.name)
                                Spacer()
                                if appState.activeProfileId == profile.id {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(.green)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                        .swipeActions {
                            if profiles.count > 1 {
                                Button(role: .destructive) {
                                    deleteProfile(profile)
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle(isOnboardingFlow ? "Choose Profile" : "Manage Profiles")
        .onAppear {
            loadProfiles()
            initializeCategoryModeIfNeeded()
        }
    }

    private func initializeCategoryModeIfNeeded() {
        guard !didInitializeCategoryMode else { return }
        allowsFlexibleCategories = appState.allowsFlexibleCategories
        didInitializeCategoryMode = true
    }

    private func loadProfiles() {
        profiles = (try? DataRepository.fetchProfiles(in: viewContext)) ?? []
    }

    private func createProfileAndMaybeCompleteOnboarding(selectAfterCreate: Bool) {
        let trimmed = newProfileName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        do {
            let profile = try DataRepository.createProfile(name: trimmed, in: viewContext)
            appState.updateCategoryMode(allowsFlexibleCategories: allowsFlexibleCategories)
            newProfileName = ""
            errorText = nil
            loadProfiles()
            if selectAfterCreate {
                selectProfile(profile)
            }
        } catch {
            errorText = "Unable to create profile."
        }
    }

    private func selectProfile(_ profile: ProfileModel) {
        appState.updateCategoryMode(allowsFlexibleCategories: allowsFlexibleCategories)

        if isOnboardingFlow {
            appState.completeOnboarding(name: profile.name, profileId: profile.id)
            if enablesDailyReminder {
                notificationService.requestAuthorization()
                notificationService.scheduleDailyReminder(userId: profile.id)
            }
        } else {
            appState.switchProfile(to: profile)
            dismiss()
        }
    }

    private func deleteProfile(_ profile: ProfileModel) {
        guard profiles.count > 1 else {
            errorText = "At least one profile is required."
            return
        }

        do {
            try DataRepository.deleteProfile(profileId: profile.id, in: viewContext)
            loadProfiles()

            if appState.activeProfileId == profile.id, let first = profiles.first {
                appState.switchProfile(to: first)
            }
        } catch {
            errorText = "Unable to delete profile."
        }
    }
}
