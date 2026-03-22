import SwiftUI

struct OnboardingFlowView: View {
    private enum Step {
        case welcome
        case profile
    }

    @State private var step: Step = .welcome
    @State private var wantsDailyReminders: Bool = true
    private let cloudAvailability = SyncStatusService.cloudAvailability()

    var body: some View {
        NavigationStack {
            Group {
                switch step {
                case .welcome:
                    welcomeStep
                case .profile:
                    ProfileManagerView(
                        isOnboardingFlow: true,
                        enablesDailyReminder: wantsDailyReminders
                    )
                }
            }
            .navigationTitle(step == .welcome ? "Welcome" : "Profile & Categories")
        }
    }

    private var welcomeStep: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Track It")
                    .font(.largeTitle.bold())
                Text("Log expenses with your voice in seconds.")
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 12) {
                Image(systemName: "waveform.circle.fill")
                VStack(alignment: .leading, spacing: 2) {
                    Text("Voice-first quick logging")
                    Text("Speak naturally. We parse amount, description, and category.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            HStack(spacing: 12) {
                Image(systemName: SyncStatusService.statusSymbol(for: cloudAvailability))
                    .foregroundStyle(SyncStatusService.statusColor(for: cloudAvailability))
                VStack(alignment: .leading, spacing: 2) {
                    Text(SyncStatusService.statusTitle(for: cloudAvailability))
                    Text(SyncStatusService.statusSubtitle(for: cloudAvailability))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Toggle("Enable daily reminders", isOn: $wantsDailyReminders)

            Spacer()

            Button {
                withAnimation(.easeInOut(duration: 0.25)) {
                    step = .profile
                }
            } label: {
                Label("Continue", systemImage: "arrow.right.circle.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(20)
    }
}
