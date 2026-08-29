import Foundation

/// An exact rupee amount held as integer paise.
///
/// Currency arithmetic never uses `Double`: ₹0.10 has no finite binary representation,
/// so a cart of floating-point prices drifts. Every amount in the app — prices, budgets,
/// per-kg rates — is paise.
public struct Money: Hashable, Codable, Sendable {
    public var paise: Int

    public init(paise: Int) {
        self.paise = paise
    }

    public static let zero = Money(paise: 0)

    /// ₹10 crore, the largest amount the app accepts from a text field.
    ///
    /// This is not arbitrary caution: without a ceiling, a long enough digit string overflows
    /// `Int` and *traps*, killing the app, and a cart of such amounts would overflow again when
    /// summed. Capping input at an amount no grocery trip approaches leaves many orders of
    /// magnitude of headroom for quantities and totals, and turns absurd input into a rejected
    /// entry rather than a crash.
    public static let maximum = Money(paise: 100_000_000_00)

    /// Exact decimal rupee value, for formatting and ratio math.
    public var decimal: Decimal {
        Decimal(paise) / 100
    }

    public var isZero: Bool { paise == 0 }
    public var isNegative: Bool { paise < 0 }
}

// MARK: - Arithmetic

extension Money: Comparable, AdditiveArithmetic {
    public static func < (lhs: Money, rhs: Money) -> Bool { lhs.paise < rhs.paise }

    public static func + (lhs: Money, rhs: Money) -> Money {
        Money(paise: lhs.paise + rhs.paise)
    }

    public static func - (lhs: Money, rhs: Money) -> Money {
        Money(paise: lhs.paise - rhs.paise)
    }

    /// Line total for a quantity of identical items.
    public static func * (lhs: Money, rhs: Int) -> Money {
        Money(paise: lhs.paise * rhs)
    }

    public static func * (lhs: Int, rhs: Money) -> Money { rhs * lhs }
}

extension Sequence<Money> {
    public func sum() -> Money {
        Money(paise: reduce(0) { $0 + $1.paise })
    }
}

// MARK: - Weight-priced items

extension Money {
    /// Price of `grams` of produce sold at `self` per kilogram.
    ///
    /// Loose vegetables and fruit are a large share of an Indian grocery trip, so this is a
    /// first-class entry path rather than something the shopper computes on the side.
    /// Rounds half-up to the paise, matching how a shop's weighing scale prints the amount.
    public func forGrams(_ grams: Int) -> Money {
        guard grams != 0 else { return .zero }
        let exact = Decimal(paise) * Decimal(grams) / 1000
        return Money(paise: Self.roundHalfUp(exact))
    }

    static func roundHalfUp(_ value: Decimal) -> Int {
        var input = value
        var rounded = Decimal()
        NSDecimalRound(&rounded, &input, 0, .plain)
        return NSDecimalNumber(decimal: rounded).intValue
    }
}

// MARK: - Formatting and parsing

extension Money {
    /// India-only for now: ₹ with lakh/crore digit grouping.
    public static let locale = Locale(identifier: "en_IN")

    /// e.g. "₹1,23,456.78"
    public var formatted: String {
        decimal.formatted(.currency(code: "INR").locale(Self.locale))
    }

    /// Drops the decimals when the amount is whole rupees — "₹250" reads faster
    /// mid-aisle than "₹250.00", and most Indian shelf prices are whole rupees.
    public var formattedCompact: String {
        let style: Decimal.FormatStyle.Currency = paise % 100 == 0
            ? .currency(code: "INR").precision(.fractionLength(0))
            : .currency(code: "INR")
        return decimal.formatted(style.locale(Self.locale))
    }

    /// Parses digits typed on the decimal pad. Accepts "250", "250.5", "1,250.75", "₹250".
    /// Returns nil for anything that is not a plain positive amount.
    public init?(input: String) {
        var cleaned = input.trimmingCharacters(in: .whitespaces)
        cleaned.removeAll { $0 == "," || $0 == "₹" || $0 == " " }
        guard !cleaned.isEmpty else { return nil }

        let parts = cleaned.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count <= 2 else { return nil }

        // A lone "." is not an amount, though ".5" is.
        guard parts.contains(where: { !$0.isEmpty }) else { return nil }

        let rupeeText = parts[0].isEmpty ? "0" : String(parts[0])
        guard rupeeText.allSatisfy(\.isNumber), let rupees = Int(rupeeText) else { return nil }

        var paisePart = 0
        if parts.count == 2 {
            let fraction = String(parts[1])
            guard fraction.count <= 2, fraction.allSatisfy(\.isNumber) else { return nil }
            // "5" after the dot means 50 paise, not 5.
            let padded = fraction.padding(toLength: 2, withPad: "0", startingAt: 0)
            guard let value = Int(padded) else { return nil }
            paisePart = value
        }

        // Every other malformed input returns nil; an overflowing one must too, not trap.
        let (scaled, didOverflow) = rupees.multipliedReportingOverflow(by: 100)
        guard !didOverflow else { return nil }
        let (total, didCarry) = scaled.addingReportingOverflow(paisePart)
        guard !didCarry, total <= Self.maximum.paise else { return nil }

        self.init(paise: total)
    }
}

extension Money: CustomStringConvertible {
    public var description: String { formatted }
}
