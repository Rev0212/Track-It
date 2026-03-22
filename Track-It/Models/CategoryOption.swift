import Foundation

struct CategoryOption: Identifiable, Hashable {
    let rawValue: String
    let displayName: String
    let systemImage: String
    let isBuiltIn: Bool

    var id: String { rawValue }
}