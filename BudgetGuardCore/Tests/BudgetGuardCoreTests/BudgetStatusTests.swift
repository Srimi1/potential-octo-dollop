import Testing
import Foundation
@testable import BudgetGuardCore

@Suite("Budget progress")
struct BudgetStatusTests {

    private let ceiling = Money(paise: 200_000) // ₹2,000 trip

    private func progress(spentPaise: Int) -> BudgetProgress {
        BudgetProgress(spent: Money(paise: spentPaise), ceiling: ceiling)
    }

    // MARK: Threshold boundaries

    @Test("just under 75% is still comfortable")
    func belowWarning() {
        #expect(progress(spentPaise: 149_999).status == .comfortable)
    }

    @Test("exactly 75% escalates to warning")
    func atWarningBoundary() {
        #expect(progress(spentPaise: 150_000).status == .warning)
    }

    @Test("just under 95% is still only a warning")
    func belowCritical() {
        #expect(progress(spentPaise: 189_999).status == .warning)
    }

    @Test("exactly 95% escalates to critical")
    func atCriticalBoundary() {
        #expect(progress(spentPaise: 190_000).status == .critical)
    }

    @Test("spending the ceiling exactly is critical, not over budget")
    func exactlyAtCeiling() {
        #expect(progress(spentPaise: 200_000).status == .critical)
    }

    @Test("one paisa past the ceiling is over budget")
    func onePaisaOver() {
        #expect(progress(spentPaise: 200_001).status == .overBudget)
    }

    @Test func emptyCartIsComfortable() {
        #expect(progress(spentPaise: 0).status == .comfortable)
    }

    // MARK: Remaining and fraction

    @Test func remainingGoesNegativeWhenOver() {
        #expect(progress(spentPaise: 250_000).remaining == Money(paise: -50_000))
        #expect(progress(spentPaise: 250_000).remaining.isNegative)
    }

    @Test func fractionIsExact() {
        #expect(progress(spentPaise: 100_000).fraction == 0.5)
    }

    @Test("gauges clamp past-full progress to 1")
    func clampedFraction() {
        #expect(progress(spentPaise: 400_000).clampedFraction == 1.0)
        #expect(progress(spentPaise: 0).clampedFraction == 0.0)
        #expect(progress(spentPaise: 100_000).clampedFraction == 0.5)
    }

    // MARK: Degenerate ceilings

    @Test("a zero ceiling with anything in the cart is over budget, not a divide by zero")
    func zeroCeiling() {
        let p = BudgetProgress(spent: Money(paise: 100), ceiling: .zero)
        #expect(p.status == .overBudget)
        #expect(p.fraction == 0)
        #expect(p.clampedFraction == 0)
    }

    @Test func zeroCeilingAndEmptyCartIsComfortable() {
        #expect(BudgetProgress(spent: .zero, ceiling: .zero).status == .comfortable)
    }

    // MARK: Custom thresholds

    @Test("a stricter shopper can escalate earlier")
    func customThresholds() {
        let strict = BudgetThresholds(warning: 0.5, critical: 0.8)
        let p = BudgetProgress(spent: Money(paise: 120_000), ceiling: ceiling, thresholds: strict)
        #expect(p.status == .warning) // 60% — comfortable under defaults
    }

    // MARK: Affordable item count

    @Test("headroom expressed in the shopper's own average item price")
    func affordableItems() {
        let p = progress(spentPaise: 150_000) // ₹500 left
        #expect(p.affordableItemCount(averageItemPrice: Money(paise: 12_000)) == 4)
    }

    @Test func noAffordableItemsWhenOverBudget() {
        let p = progress(spentPaise: 250_000)
        #expect(p.affordableItemCount(averageItemPrice: Money(paise: 5_000)) == nil)
    }

    @Test func noAffordableItemsWithoutAnAverage() {
        let p = progress(spentPaise: 100_000)
        #expect(p.affordableItemCount(averageItemPrice: .zero) == nil)
    }

    // MARK: Escalation

    @Test func onlyNonComfortableStatesBuzz() {
        #expect(!BudgetStatus.comfortable.isEscalation)
        #expect(BudgetStatus.warning.isEscalation)
        #expect(BudgetStatus.critical.isEscalation)
        #expect(BudgetStatus.overBudget.isEscalation)
    }
}
