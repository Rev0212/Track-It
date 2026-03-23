import CoreData
import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.managedObjectContext) private var viewContext
    @State private var profiles: [ProfileModel] = []
    @State private var dailyReminderEnabled: Bool = false
    @State private var smartReminderEnabled: Bool = false
    @State private var weeklySummaryEnabled: Bool = false
    private let cloudAvailability = SyncStatusService.cloudAvailability()
    private let notificationService = NotificationService()

    var body: some View {
        NavigationStack {
            Form {
                Section("Account") {
                    Text("Active: \(appState.activeProfileName)")

                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Label(
                                SyncStatusService.statusTitle(for: cloudAvailability),
                                systemImage: SyncStatusService.statusSymbol(for: cloudAvailability)
                            )
                            .foregroundStyle(SyncStatusService.statusColor(for: cloudAvailability))
                            Spacer()
                        }

                        Text(SyncStatusService.statusSubtitle(for: cloudAvailability))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(10)
                    .background(Color(.secondarySystemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                    Picker("Switch Profile", selection: selectedProfileBinding) {
                        ForEach(profiles) { profile in
                            Text(profile.name).tag(Optional(profile.id))
                        }
                    }

                    NavigationLink("Manage Profiles") {
                        ProfileManagerView(isOnboardingFlow: false, enablesDailyReminder: dailyReminderEnabled)
                    }

                    NavigationLink("Category Manager") {
                        CategoryManagerView()
                    }
                }

                Section("Notifications") {
                    Toggle("Daily Reminder", isOn: $dailyReminderEnabled)
                        .onChange(of: dailyReminderEnabled) { _, enabled in
                            applyNotificationPreferences(requestAuth: enabled)
                        }

                    Toggle("Smart Reminder", isOn: $smartReminderEnabled)
                        .onChange(of: smartReminderEnabled) { _, enabled in
                            applyNotificationPreferences(requestAuth: enabled)
                        }

                    Toggle("Weekly Summary", isOn: $weeklySummaryEnabled)
                        .onChange(of: weeklySummaryEnabled) { _, enabled in
                            applyNotificationPreferences(requestAuth: enabled)
                        }
                }

                Section("Budgeting") {
                    NavigationLink("Budget Manager") {
                        BudgetManagerView()
                    }
                }

                Section("Siri") {
                    NavigationLink("Test Siri Actions") {
                        SiriTestView()
                    }
                }

                Section {
                    Button("Logout", role: .destructive) {
                        appState.logout()
                    }
                }
            }
            .navigationTitle("Settings")
            .onAppear {
                loadProfiles()
                loadReminderPreferencesForActiveProfile()
            }
            .onChange(of: appState.activeProfileId) { _, _ in
                loadReminderPreferencesForActiveProfile()
            }
        }
    }

    private var selectedProfileBinding: Binding<UUID?> {
        Binding {
            appState.activeProfileId
        } set: { newValue in
            guard
                let newValue,
                let profile = profiles.first(where: { $0.id == newValue })
            else {
                return
            }
            appState.switchProfile(to: profile)
        }
    }

    private func loadProfiles() {
        profiles = (try? DataRepository.fetchProfiles(in: viewContext)) ?? []
    }

    private func loadReminderPreferencesForActiveProfile() {
        guard let userId = appState.activeProfileId else {
            dailyReminderEnabled = false
            smartReminderEnabled = false
            weeklySummaryEnabled = false
            return
        }

        let prefs = ReminderPreferencesStore.load(for: userId)
        dailyReminderEnabled = prefs.dailyEnabled
        smartReminderEnabled = prefs.smartEnabled
        weeklySummaryEnabled = prefs.weeklySummaryEnabled
    }

    private func applyNotificationPreferences(requestAuth: Bool) {
        guard let userId = appState.activeProfileId else { return }

        if requestAuth {
            notificationService.requestAuthorization()
        }

        let prefs = ReminderPreferences(
            dailyEnabled: dailyReminderEnabled,
            smartEnabled: smartReminderEnabled,
            weeklySummaryEnabled: weeklySummaryEnabled,
            dailyHour: 20,
            dailyMinute: 0
        )

        ReminderPreferencesStore.save(prefs, for: userId)
        notificationService.applyPreferences(prefs, userId: userId, in: viewContext)
    }
}
