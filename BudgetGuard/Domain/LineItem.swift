import Foundation
import SwiftData
import BudgetGuardCore

/// How an item's price got into the cart. Phase 1 only produces `.manual` and `.weight`;
/// the scanning cases are reserved so Phase 3 doesn't need a migration.
enum CaptureMethod: String, Codable, CaseIterable, Sendable {
    case manual
    case weight
    case tagOCR
    case barcode

    var symbolName: String {
        switch self {
        case .manual: "keyboard"
        case .weight: "scalemass"
        case .tagOCR: "text.viewfinder"
        case .barcode: "barcode.viewfinder"
        }
    }
}

@Model
final class LineItem {
    var id: UUID = UUID()

    var name: String = ""
    /// Unit price. The line total is this times `quantity`.
    var pricePaise: Int = 0
    var quantity: Int = 1
    var captureMethodRaw: String = CaptureMethod.manual.rawValue

    /// Set only for weight-priced produce, so the item can be shown as "730 g @ ₹47.50/kg"
    /// and edited later without losing what the shopper actually typed.
    var perKgRatePaise: Int?
    var grams: Int?

    /// Reserved for Phase 3 — a scanned barcode is kept even when the name lookup misses.
    var barcode: String?

    var addedAt: Date = Date()
    var modifiedAt: Date = Date()

    var trip: Trip?

    init(
        name: String,
        price: Money,
        quantity: Int = 1,
        captureMethod: CaptureMethod = .manual,
        addedAt: Date = .now
    ) {
        self.id = UUID()
        self.name = name
        self.pricePaise = price.paise
        self.quantity = quantity
        self.captureMethodRaw = captureMethod.rawValue
        self.addedAt = addedAt
        self.modifiedAt = addedAt
    }

    /// Weight-priced produce: the unit price is derived from rate × weight, and both inputs
    /// are retained for display and editing.
    convenience init(
        name: String,
        perKgRate: Money,
        grams: Int,
        quantity: Int = 1,
        addedAt: Date = .now
    ) {
        self.init(
            name: name,
            price: perKgRate.forGrams(grams),
            quantity: quantity,
            captureMethod: .weight,
            addedAt: addedAt
        )
        self.perKgRatePaise = perKgRate.paise
        self.grams = grams
    }
}

extension LineItem {
    var price: Money {
        get { Money(paise: pricePaise) }
        set { pricePaise = newValue.paise; touch() }
    }

    var lineTotal: Money { price * quantity }

    var captureMethod: CaptureMethod {
        CaptureMethod(rawValue: captureMethodRaw) ?? .manual
    }

    var perKgRate: Money? {
        perKgRatePaise.map(Money.init(paise:))
    }

    /// "730 g @ ₹47.50/kg" for weight items, nil for everything else.
    var weightDescription: String? {
        guard let grams, let perKgRate else { return nil }
        let weight = grams >= 1000
            ? "\(Decimal(grams) / 1000) kg"
            : "\(grams) g"
        return "\(weight) @ \(perKgRate.formattedCompact)/kg"
    }

    func touch(_ date: Date = .now) {
        modifiedAt = date
        trip?.touch(date)
    }
}
