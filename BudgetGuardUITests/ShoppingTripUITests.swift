import XCTest

/// Thin smoke suite over the one flow that must never break: start a trip, log items,
/// watch the total move, finish. Deeper logic is covered by the unit tests.
final class ShoppingTripUITests: XCTestCase {

    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-uitesting"]
        app.launch()
    }

    // MARK: Helpers

    private func startTrip(budget: String) {
        let budgetField = app.textFields["budgetField"]
        XCTAssertTrue(budgetField.waitForExistence(timeout: 10), "Start screen never appeared")

        budgetField.tap()
        budgetField.clearText()
        budgetField.typeText(budget)

        app.buttons["Start shopping"].tap()
        XCTAssertTrue(
            app.buttons["Add item"].waitForExistence(timeout: 5),
            "Did not land on the active trip screen"
        )
    }

    private func addItem(price: String) {
        app.buttons["Add item"].tap()

        let priceField = app.textFields["priceField"]
        XCTAssertTrue(priceField.waitForExistence(timeout: 5), "Entry sheet never appeared")
        priceField.tap()
        priceField.typeText(price)

        app.buttons["Add"].tap()
        XCTAssertTrue(
            app.buttons["Add item"].waitForExistence(timeout: 5),
            "Entry sheet did not dismiss"
        )
    }

    /// A merged accessibility element surfaces under whichever element type SwiftUI picks,
    /// so match on identifier across the whole tree rather than guessing the type.
    private var gauge: XCUIElement {
        app.descendants(matching: .any)["budgetGauge"].firstMatch
    }

    private var gaugeLabel: String {
        XCTAssertTrue(gauge.waitForExistence(timeout: 5), "Budget gauge never appeared")
        return gauge.label
    }

    private var gaugeStatus: String {
        XCTAssertTrue(gauge.waitForExistence(timeout: 5), "Budget gauge never appeared")
        return gauge.value as? String ?? ""
    }

    // MARK: Tests

    func testRunningTotalUpdatesAsItemsAreAdded() {
        startTrip(budget: "2000")

        XCTAssertTrue(app.staticTexts["Cart is empty"].exists, "New trip should start empty")
        XCTAssertTrue(gaugeLabel.contains("2,000"), "Expected full budget remaining: \(gaugeLabel)")

        addItem(price: "250")
        XCTAssertTrue(
            gaugeLabel.contains("1,750"),
            "Remaining should drop to ₹1,750, was: \(gaugeLabel)"
        )

        addItem(price: "125.50")
        XCTAssertTrue(
            gaugeLabel.contains("1,624.50"),
            "Remaining should be ₹1,624.50, was: \(gaugeLabel)"
        )
    }

    func testWarningStatesEscalateAsTheCeilingApproaches() {
        startTrip(budget: "1000")
        XCTAssertEqual(gaugeStatus, "On track")

        addItem(price: "800")               // 80% — past the 75% warning line
        XCTAssertEqual(gaugeStatus, "Getting close", "Should warn at 80% of the ceiling")

        addItem(price: "160")               // 96% — past the 95% critical line
        XCTAssertEqual(gaugeStatus, "Almost at your limit")

        addItem(price: "100")               // 106%
        XCTAssertEqual(gaugeStatus, "Over budget")
        XCTAssertTrue(gaugeLabel.contains("60"), "Should show ₹60 over: \(gaugeLabel)")
    }

    func testUndoRemovesTheItemJustAdded() {
        startTrip(budget: "2000")
        addItem(price: "250")

        let undo = app.buttons["Undo"]
        XCTAssertTrue(undo.waitForExistence(timeout: 3), "Undo toast should follow every add")
        undo.tap()

        XCTAssertTrue(
            app.staticTexts["Cart is empty"].waitForExistence(timeout: 3),
            "Undo should empty the cart again"
        )
        XCTAssertTrue(gaugeLabel.contains("2,000"), "Budget should be whole again: \(gaugeLabel)")
    }

    func testWeightPricedProduceComputesItsOwnPrice() {
        startTrip(budget: "2000")
        app.buttons["Add item"].tap()

        let weightSegment = app.segmentedControls.buttons["By weight"]
        XCTAssertTrue(weightSegment.waitForExistence(timeout: 5), "Entry mode picker missing")
        weightSegment.tap()
        XCTAssertTrue(weightSegment.isSelected, "Tapping the segment should switch to weight mode")

        let rateField = app.textFields["rateField"]
        XCTAssertTrue(rateField.waitForExistence(timeout: 5), "Weight fields never appeared")
        rateField.tap()
        rateField.typeText("47.50")

        let gramsField = app.textFields["gramsField"]
        gramsField.tap()
        gramsField.typeText("730")

        // ₹47.50/kg × 730 g = ₹34.68
        let computedPrice = app.staticTexts
            .matching(NSPredicate(format: "label CONTAINS %@", "34.68"))
            .firstMatch
        XCTAssertTrue(
            computedPrice.waitForExistence(timeout: 3),
            "Sheet should show the computed price before adding"
        )

        app.buttons["Add"].tap()
        XCTAssertTrue(app.buttons["Add item"].waitForExistence(timeout: 5))
        XCTAssertTrue(
            gaugeLabel.contains("1,965.32"),
            "Remaining should be ₹1,965.32, was: \(gaugeLabel)"
        )
    }

    /// The thresholds are stored in Settings but consumed in the trip screen; nothing below
    /// the UI proves that wiring exists, so it is checked here.
    func testCustomWarningThresholdChangesWhenTheGaugeEscalates() {
        app.buttons["Settings"].tap()

        let warnSlider = app.sliders.firstMatch
        XCTAssertTrue(warnSlider.waitForExistence(timeout: 5), "Settings never appeared")
        warnSlider.adjust(toNormalizedSliderPosition: 0)   // 50% of the 50...90 range
        app.buttons["Done"].tap()

        startTrip(budget: "1000")
        addItem(price: "600")                              // 60% — fine under the 75% default

        XCTAssertEqual(
            gaugeStatus,
            "Getting close",
            "A 50% warning threshold should escalate at 60% of the ceiling"
        )
    }

    func testFinishingATripReturnsToTheStartScreen() {
        startTrip(budget: "2000")
        addItem(price: "250")

        app.buttons["Finish"].tap()
        app.buttons["Finish trip"].tap()

        XCTAssertTrue(
            app.staticTexts["What's your limit today?"].waitForExistence(timeout: 5),
            "Finishing should return to the new-trip screen"
        )
    }
}

private extension XCUIElement {
    /// Clears a text field that already holds the default budget.
    func clearText() {
        guard let existing = value as? String, !existing.isEmpty else { return }
        typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: existing.count))
    }
}
