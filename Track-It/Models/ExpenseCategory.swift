import Foundation

enum ExpenseCategory: String, CaseIterable, Identifiable {
    case foodDining
    case fruits
    case transport
    case shopping
    case health
    case entertainment
    case billsUtilities
    case education
    case travel
    case other

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .foodDining:
            return "Food & Dining"
        case .fruits:
            return "Fruits"
        case .transport:
            return "Transport"
        case .shopping:
            return "Shopping"
        case .health:
            return "Health"
        case .entertainment:
            return "Entertainment"
        case .billsUtilities:
            return "Bills & Utilities"
        case .education:
            return "Education"
        case .travel:
            return "Travel"
        case .other:
            return "Other"
        }
    }

    var symbolName: String {
        switch self {
        case .foodDining:
            return "fork.knife"
        case .fruits:
            return "apple.logo"
        case .transport:
            return "car.fill"
        case .shopping:
            return "cart.fill"
        case .health:
            return "heart.fill"
        case .entertainment:
            return "tv.fill"
        case .billsUtilities:
            return "bolt.fill"
        case .education:
            return "book.fill"
        case .travel:
            return "airplane"
        case .other:
            return "questionmark.circle"
        }
    }
}
