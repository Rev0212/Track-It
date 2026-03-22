import SwiftUI

enum UITheme {
    static let cornerRadius: CGFloat = 16
    static let cardPadding: CGFloat = 14
}

extension ExpenseCategory {
    var tintColor: Color {
        switch self {
        case .foodDining:
            return .orange
        case .fruits:
            return .green
        case .transport:
            return .blue
        case .shopping:
            return .mint
        case .health:
            return .red
        case .entertainment:
            return .purple
        case .billsUtilities:
            return .yellow
        case .education:
            return .indigo
        case .travel:
            return .teal
        case .other:
            return .gray
        }
    }
}
