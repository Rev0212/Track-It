import SwiftUI
import CoreData

struct MainTabView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.managedObjectContext) private var viewContext
    
    var body: some View {
        TabView {
            DashboardView()
                .tabItem {
                    Label("Home", systemImage: "house.fill")
                }
            
            AnalyticsView()
                .tabItem {
                    Label("Analytics", systemImage: "chart.pie.fill")
                }
            
            HistoryView()
                .tabItem {
                    Label("History", systemImage: "clock.fill")
                }
            
            SettingsView()
                .tabItem {
                    Label("Settings", systemImage: "gearshape.fill")
                }
        }
        .tint(.blue)
        .task {
            await bootstrapActiveProfileIfNeeded()
        }
    }

    private func bootstrapActiveProfileIfNeeded() async {
        guard appState.activeProfileId == nil else { return }
        do {
            let profiles = try DataRepository.fetchProfiles(in: viewContext)
            if let first = profiles.first {
                appState.switchProfile(to: first)
            }
        } catch {
            // No-op: UI already handles no profile case.
        }
    }
}
