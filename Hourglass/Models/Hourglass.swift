import Foundation
import SQLiteData

@Table("hourglasses")
struct Hourglass: Identifiable, Hashable, Sendable {
    let id: UUID
    var durationMinutes: Int
    var createdAt: Date
}
