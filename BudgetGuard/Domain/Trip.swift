import Foundation
import SwiftData
import BudgetGuardCore

@Model
final class Trip {
    /// Client-generated so a record keeps its identity if this ever syncs through CloudKit.
    /// Deliberately not `@Attribute(.unique)` — uniqueness constraints are incompatible with
    /// CloudKit mirroring, and UUID collisions are not a real risk.
    var id: UUID = UUID()

    var name: String = ""
    var budgetPaise: Int = 0
    var statusRaw: String = TripState.active.rawValue
    var startedAt: Date = Date()
    var completedAt: Date?
    var modifiedAt: Date = Date()

    var store: Store?

    @Relationship(deleteRule: .cascade, inverse: \LineItem.trip)
    var items: [LineItem]? = []

    init(name: String, budget: Money, store: Store? = nil, startedAt: Date = .now) {
        self.id = UUID()
        self.name = name
        self.budgetPaise = budget.paise
        self.statusRaw = TripState.active.rawValue
        self.startedAt = startedAt
        self.modifiedAt = startedAt
        self.store = store
        self.items = []
    }
}

enum TripState: String, Codable, CaseIterable, Sendable {
    case active
    case completed
}

extension Trip {
    var budget: Money {
        get { Money(paise: budgetPaise) }
        set { budgetPaise = newValue.paise; touch() }
    }

    var state: TripState {
        get { TripState(rawValue: statusRaw) ?? .active }
        set { statusRaw = newValue.rawValue; touch() }
    }

    /// SwiftData models optional-to-many relationships as `[LineItem]?`; every read site
    /// wants a plain array, most recent first.
    var sortedItems: [LineItem] {
        (items ?? []).sorted { $0.addedAt > $1.addedAt }
    }

    var itemCount: Int { items?.count ?? 0 }

    /// The running total. Always derived from the line items, never stored — a cached total
    /// is the classic way for a budget app to start lying to its user.
    var spent: Money {
        (items ?? []).map(\.lineTotal).sum()
    }

    /// Spend against the ceiling. Callers pass the shopper's own escalation thresholds —
    /// a `@Model` extension has no route to the settings row, so the view supplies them.
    func progress(thresholds: BudgetThresholds = .default) -> BudgetProgress {
        BudgetProgress(spent: spent, ceiling: budget, thresholds: thresholds)
    }

    /// Mean price of a single unit, used to phrase headroom as "about N more items".
    ///
    /// Divides by total quantity rather than line count: three ₹60 curd cups on one line are
    /// three items to a shopper deciding what else fits, not one ₹180 item.
    var averageItemPrice: Money {
        let units = (items ?? []).reduce(0) { $0 + $1.quantity }
        guard units > 0 else { return .zero }
        return Money(paise: spent.paise / units)
    }

    func touch(_ date: Date = .now) {
        modifiedAt = date
    }

    /// Detaches an item from the cart before it is deleted.
    ///
    /// `ModelContext.delete` alone does not update the inverse relationship until the context
    /// is saved and change-processed, so a total read immediately after a swipe-delete would
    /// still include the removed item. Breaking the link here keeps `spent` honest the instant
    /// the row disappears.
    func detach(_ item: LineItem) {
        items?.removeAll { $0.id == item.id }
        item.trip = nil
        touch()
    }

    func complete(at date: Date = .now) {
        state = .completed
        completedAt = date
        touch(date)
    }
}
