import Foundation
import SwiftUI

enum CloudAvailability {
    case available
    case unavailable
}

struct SyncStatusService {
    static func cloudAvailability() -> CloudAvailability {
        FileManager.default.ubiquityIdentityToken != nil ? .available : .unavailable
    }

    static func statusTitle(for availability: CloudAvailability) -> String {
        switch availability {
        case .available:
            return "Sync Active"
        case .unavailable:
            return "Local Only"
        }
    }

    static func statusSubtitle(for availability: CloudAvailability) -> String {
        switch availability {
        case .available:
            return "iCloud is connected and syncing in the background."
        case .unavailable:
            return "Sign in to iCloud to enable cross-device sync."
        }
    }

    static func statusSymbol(for availability: CloudAvailability) -> String {
        switch availability {
        case .available:
            return "icloud.fill"
        case .unavailable:
            return "icloud.slash.fill"
        }
    }

    static func statusColor(for availability: CloudAvailability) -> Color {
        switch availability {
        case .available:
            return .green
        case .unavailable:
            return .orange
        }
    }
}
