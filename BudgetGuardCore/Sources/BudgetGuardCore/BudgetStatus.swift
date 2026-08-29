import Foundation

/// How close a trip is to its ceiling. Drives colour, haptics, and the Live Activity.
public enum BudgetStatus: String, Codable, Sendable, CaseIterable {
    case comfortable
    case warning
    case critical
    case overBudget

    /// Whether crossing *into* this state deserves a haptic. Going back down is silent —
    /// removing an item shouldn't buzz.
    public var isEscalation: Bool {
        switch self {
        case .comfortable: false
        case .warning, .critical, .overBudget: true
        }
    }
}

/// Fractions of the ceiling at which the UI escalates. User-tunable in Settings.
public struct BudgetThresholds: Hashable, Codable, Sendable {
    public var warning: Decimal
    public var critical: Decimal

    public init(warning: Decimal = 0.75, critical: Decimal = 0.95) {
        self.warning = warning
        self.critical = critical
    }

    public static let `default` = BudgetThresholds()
}

/// A trip's spend measured against its ceiling. Everything here is derived — never stored —
/// so the total can't drift out of sync with the item list.
public struct BudgetProgress: Hashable, Sendable {
    public let spent: Money
    public let ceiling: Money
    public let status: BudgetStatus
    /// Spent ÷ ceiling. Can exceed 1. Zero when the ceiling is zero.
    public let fraction: Decimal

    public init(spent: Money, ceiling: Money, thresholds: BudgetThresholds = .default) {
        self.spent = spent
        self.ceiling = ceiling

        guard ceiling.paise > 0 else {
            self.fraction = 0
            self.status = spent.paise > 0 ? .overBudget : .comfortable
            return
        }

        let fraction = Decimal(spent.paise) / Decimal(ceiling.paise)
        self.fraction = fraction

        self.status = if spent > ceiling {
            .overBudget
        } else if fraction >= thresholds.critical {
            .critical
        } else if fraction >= thresholds.warning {
            .warning
        } else {
            .comfortable
        }
    }

    /// Headroom left. Negative once the ceiling is blown, which the UI shows as "over by ₹X".
    public var remaining: Money { ceiling - spent }

    /// Progress clamped to 0...1 for gauges that can't render past full.
    public var clampedFraction: Double {
        let value = NSDecimalNumber(decimal: fraction).doubleValue
        return min(max(value, 0), 1)
    }

    /// "about 4 more items" — headroom expressed in the shopper's own average item price,
    /// which is far more actionable mid-aisle than a bare rupee figure.
    /// Nil when over budget or when there's nothing to average yet.
    public func affordableItemCount(averageItemPrice: Money) -> Int? {
        guard averageItemPrice.paise > 0, remaining.paise > 0 else { return nil }
        return remaining.paise / averageItemPrice.paise
    }
}
