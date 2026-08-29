import Testing
import Foundation
@testable import BudgetGuardCore

@Suite("Money")
struct MoneyTests {

    // MARK: Arithmetic

    @Test func addsAndSubtractsExactly() {
        #expect(Money(paise: 1050) + Money(paise: 2575) == Money(paise: 3625))
        #expect(Money(paise: 1000) - Money(paise: 2500) == Money(paise: -1500))
    }

    @Test("a cart of amounts that are inexact in binary sums exactly")
    func summingAvoidsFloatingPointDrift() {
        // 0.1 + 0.2 in Double is 0.30000000000000004; in paise it is simply 30.
        let cart = [Money(paise: 10), Money(paise: 20)]
        #expect(cart.sum() == Money(paise: 30))

        // A hundred ₹0.07 items must land on exactly ₹7.00.
        let many = Array(repeating: Money(paise: 7), count: 100)
        #expect(many.sum() == Money(paise: 700))
    }

    @Test func multipliesByQuantity() {
        #expect(Money(paise: 4550) * 3 == Money(paise: 13650))
        #expect(2 * Money(paise: 500) == Money(paise: 1000))
    }

    @Test func emptySumIsZero() {
        #expect([Money]().sum() == .zero)
    }

    // MARK: Weight pricing

    @Test("₹47.50/kg × 730 g rounds half-up to ₹34.68")
    func weightPricingRoundsHalfUp() {
        // 4750 paise × 730 / 1000 = 3467.5 → 3468
        #expect(Money(paise: 4750).forGrams(730) == Money(paise: 3468))
    }

    @Test(
        "weight pricing across common produce amounts",
        arguments: [
            (perKg: 4000, grams: 500, expected: 2000),   // exact half kilo
            (perKg: 6000, grams: 250, expected: 1500),   // quarter kilo
            (perKg: 3300, grams: 1000, expected: 3300),  // exactly one kilo
            (perKg: 3300, grams: 1500, expected: 4950),  // one and a half
            (perKg: 9999, grams: 1, expected: 10),       // 9.999 → 10, half-up
            (perKg: 4999, grams: 1, expected: 5),        // 4.999 → 5
            (perKg: 1000, grams: 1, expected: 1),        // 1.0 exact
        ]
    )
    func weightPricing(perKg: Int, grams: Int, expected: Int) {
        #expect(Money(paise: perKg).forGrams(grams) == Money(paise: expected))
    }

    @Test func zeroWeightCostsNothing() {
        #expect(Money(paise: 9900).forGrams(0) == .zero)
    }

    // MARK: Parsing decimal-pad input

    @Test(
        "accepted decimal-pad input",
        arguments: [
            ("250", 25000),
            ("250.5", 25050),      // one decimal digit means 50 paise, not 5
            ("250.50", 25050),
            ("0.99", 99),
            (".5", 50),
            ("1,250.75", 125075),  // grouping separators tolerated
            ("₹250", 25000),
            (" 250 ", 25000),
            ("1234567", 123456700),
        ]
    )
    func parsesInput(_ text: String, _ expectedPaise: Int) {
        #expect(Money(input: text) == Money(paise: expectedPaise))
    }

    @Test(
        "rejected input",
        arguments: [
            "", "  ", "abc", "12.345", "1.2.3", "12a", "-50", "12-",
            ".", " . ", "₹.", ",.",           // a separator alone is not an amount
        ]
    )
    func rejectsBadInput(_ text: String) {
        #expect(Money(input: text) == nil)
    }

    @Test(
        "absurd input is rejected rather than trapping on integer overflow",
        arguments: [
            "99999999999999999",        // 17 digits — used to overflow on × 100
            "999999999999999999",       // 18
            "9223372036854775807",      // Int.max
            "92233720368547758.10",
            "99999999999999999999",     // 20 — Int() already rejects this one
        ]
    )
    func rejectsOverflowingInput(_ text: String) {
        #expect(Money(input: text) == nil)
    }

    @Test("input is capped at the supported maximum")
    func rejectsAmountsAboveTheCeiling() {
        #expect(Money(input: "100000000") == Money.maximum)      // ₹10 crore exactly
        #expect(Money(input: "100000001") == nil)
        #expect(Money(input: "100000000.01") == nil)
    }

    @Test("the cap leaves room for quantities and whole carts to stay exact")
    func capLeavesHeadroomForTotals() {
        // 99 of the largest allowed item, then a hundred such lines, must not overflow.
        let line = Money.maximum * 99
        let cart = Array(repeating: line, count: 100).sum()
        #expect(cart.paise > 0, "a full cart of maximum-priced items must not wrap")
    }

    // MARK: Formatting

    @Test func formatsWithIndianDigitGrouping() {
        // Lakh grouping: 1,23,456.78 — not 123,456.78
        let formatted = Money(paise: 12_345_678).formatted
        #expect(formatted.contains("1,23,456"))
        #expect(formatted.contains("₹"))
    }

    @Test("whole rupees drop the decimals for faster reading")
    func compactFormatting() {
        #expect(Money(paise: 25000).formattedCompact.contains("250"))
        #expect(!Money(paise: 25000).formattedCompact.contains("."))
        #expect(Money(paise: 25050).formattedCompact.contains("250.50"))
    }

    @Test func roundTripsThroughParsingAndFormatting() {
        for paise in [1, 99, 100, 12345, 999_999] {
            let money = Money(paise: paise)
            let text = String(describing: money.decimal)
            #expect(Money(input: text) == money)
        }
    }
}
