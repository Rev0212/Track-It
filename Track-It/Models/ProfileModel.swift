import Foundation

struct ProfileModel: Identifiable, Equatable {
    let id: UUID
    var name: String
    let createdAt: Date
}
