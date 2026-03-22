import Foundation

enum DashboardPeriod: String, CaseIterable, Identifiable {
    case day
    case week
    case month
    case quarter

    var id: String { rawValue }

    var title: String {
        switch self {
        case .day:
            return "Day"
        case .week:
            return "Week"
        case .month:
            return "Month"
        case .quarter:
            return "Quarter"
        }
    }
}
