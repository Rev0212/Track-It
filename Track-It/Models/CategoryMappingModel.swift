import Foundation

struct CategoryMappingModel: Identifiable, Equatable {
    let id: UUID
    let userId: UUID
    var keyword: String
    var categoryRaw: String
    var createdAt: Date
}
