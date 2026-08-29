import Foundation
import SwiftData

/// Where a trip happened. Phase 1 uses this only to label and group trips; per-store
/// defaults (and, on the roadmap, per-store tag-parsing hints) hang off it later.
@Model
final class Store {
    var id: UUID = UUID()
    var name: String = ""
    var createdAt: Date = Date()
    var modifiedAt: Date = Date()

    @Relationship(inverse: \Trip.store)
    var trips: [Trip]? = []

    init(name: String, createdAt: Date = .now) {
        self.id = UUID()
        self.name = name
        self.createdAt = createdAt
        self.modifiedAt = createdAt
        self.trips = []
    }
}
