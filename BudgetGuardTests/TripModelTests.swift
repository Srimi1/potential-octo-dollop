import Testing
import Foundation
import SwiftData
import BudgetGuardCore
@testable import BudgetGuard

@MainActor
@Suite("Trip model")
struct TripModelTests {

    private func makeContext() throws -> ModelContext {
        ModelContext(try ModelContainerFactory.inMemory())
    }

    private func makeTrip(
        in context: ModelContext,
        budgetPaise: Int = 200_000
    ) -> Trip {
        let trip = Trip(name: "Test trip", budget: Money(paise: budgetPaise))
        context.insert(trip)
        return trip
    }

    @discardableResult
    private func addItem(
        _ name: String,
        paise: Int,
        quantity: Int = 1,
        to trip: Trip,
        in context: ModelContext
    ) -> LineItem {
        let item = LineItem(name: name, price: Money(paise: paise), quantity: quantity)
        item.trip = trip
        context.insert(item)
        return item
    }

    // MARK: Running total

    @Test("the total is derived from items, so it can never drift out of sync")
    func spentSumsLineItems() throws {
        let context = try makeContext()
        let trip = makeTrip(in: context)

        #expect(trip.spent == .zero)

        addItem("Atta", paise: 26_500, to: trip, in: context)
        addItem("Milk", paise: 3_300, to: trip, in: context)
        #expect(trip.spent == Money(paise: 29_800))
    }

    @Test func quantityMultipliesIntoTheTotal() throws {
        let context = try makeContext()
        let trip = makeTrip(in: context)
        addItem("Curd cup", paise: 3_000, quantity: 4, to: trip, in: context)

        #expect(trip.spent == Money(paise: 12_000))
        #expect(trip.itemCount == 1)
    }

    @Test("a hand-computed cart matches to the paisa")
    func realisticCartTotal() throws {
        let context = try makeContext()
        let trip = makeTrip(in: context, budgetPaise: 200_000)

        addItem("Atta 5kg", paise: 26_500, to: trip, in: context)
        addItem("Toor dal 1kg", paise: 17_900, to: trip, in: context)
        addItem("Milk 1L", paise: 6_600, quantity: 2, to: trip, in: context)
        addItem("Eggs (6)", paise: 4_500, to: trip, in: context)

        let tomatoes = LineItem(name: "Tomatoes", perKgRate: Money(paise: 4_750), grams: 730)
        tomatoes.trip = trip
        context.insert(tomatoes)

        // 265.00 + 179.00 + 2×66.00 + 45.00 + 34.68 = 655.68
        #expect(trip.spent == Money(paise: 65_568))
        #expect(trip.progress().status == .comfortable)
    }

    // MARK: Weight items

    @Test func weightItemsKeepTheirInputsForEditingAndDisplay() throws {
        let context = try makeContext()
        let trip = makeTrip(in: context)

        let item = LineItem(name: "Onions", perKgRate: Money(paise: 3_200), grams: 1500)
        item.trip = trip
        context.insert(item)

        #expect(item.price == Money(paise: 4_800))
        #expect(item.captureMethod == .weight)
        #expect(item.perKgRate == Money(paise: 3_200))
        #expect(item.grams == 1500)
        #expect(item.weightDescription == "1.5 kg @ ₹32/kg")
    }

    @Test func subKiloWeightsShowInGrams() throws {
        let item = LineItem(name: "Chillies", perKgRate: Money(paise: 8_000), grams: 250)
        #expect(item.weightDescription == "250 g @ ₹80/kg")
    }

    // MARK: Status transitions

    @Test("adding items walks the trip through every warning state")
    func statusEscalatesWithSpending() throws {
        let context = try makeContext()
        let trip = makeTrip(in: context, budgetPaise: 100_000) // ₹1,000

        addItem("A", paise: 50_000, to: trip, in: context)
        #expect(trip.progress().status == .comfortable)

        addItem("B", paise: 30_000, to: trip, in: context)  // 80%
        #expect(trip.progress().status == .warning)

        addItem("C", paise: 16_000, to: trip, in: context)  // 96%
        #expect(trip.progress().status == .critical)

        addItem("D", paise: 10_000, to: trip, in: context)  // 106%
        #expect(trip.progress().status == .overBudget)
        #expect(trip.progress().remaining == Money(paise: -6_000))
    }

    @Test func removingAnItemDeEscalates() throws {
        let context = try makeContext()
        let trip = makeTrip(in: context, budgetPaise: 100_000)
        addItem("A", paise: 90_000, to: trip, in: context)
        let extra = addItem("B", paise: 30_000, to: trip, in: context)

        #expect(trip.progress().status == .overBudget)

        // The path a swipe-delete takes: detach first, so the total is correct immediately
        // rather than after the next context save.
        trip.detach(extra)
        context.delete(extra)
        #expect(trip.progress().status == .warning)
        #expect(trip.itemCount == 1)
    }

    // MARK: Relationship behaviour

    @Test("deleting a trip takes its items with it")
    func cascadeDelete() throws {
        let context = try makeContext()
        let trip = makeTrip(in: context)
        addItem("A", paise: 1_000, to: trip, in: context)
        addItem("B", paise: 2_000, to: trip, in: context)
        try context.save()

        #expect(try context.fetchCount(FetchDescriptor<LineItem>()) == 2)

        context.delete(trip)
        try context.save()

        #expect(try context.fetchCount(FetchDescriptor<LineItem>()) == 0)
    }

    @Test("the cart lists newest first")
    func itemsSortNewestFirst() throws {
        let context = try makeContext()
        let trip = makeTrip(in: context)
        let base = Date(timeIntervalSince1970: 1_700_000_000)

        for (offset, name) in ["first", "second", "third"].enumerated() {
            let item = LineItem(
                name: name,
                price: Money(paise: 1_000),
                addedAt: base.addingTimeInterval(Double(offset) * 60)
            )
            item.trip = trip
            context.insert(item)
        }

        #expect(trip.sortedItems.map(\.name) == ["third", "second", "first"])
    }

    // MARK: Persistence across launches

    @Test("an in-progress trip survives a relaunch")
    func activeTripIsRecoverable() throws {
        let context = try makeContext()
        let trip = makeTrip(in: context)
        addItem("Atta", paise: 26_500, to: trip, in: context)
        try context.save()

        // The query AppRoot uses to decide what to show on launch.
        let descriptor = FetchDescriptor<Trip>(
            predicate: #Predicate { $0.statusRaw == "active" }
        )
        let recovered = try context.fetch(descriptor)

        #expect(recovered.count == 1)
        #expect(recovered.first?.spent == Money(paise: 26_500))
    }

    @Test func completingATripTakesItOutOfTheActiveQuery() throws {
        let context = try makeContext()
        let trip = makeTrip(in: context)
        trip.complete()
        try context.save()

        let descriptor = FetchDescriptor<Trip>(
            predicate: #Predicate { $0.statusRaw == "active" }
        )
        #expect(try context.fetchCount(descriptor) == 0)
        #expect(trip.state == .completed)
        #expect(trip.completedAt != nil)
    }

    // MARK: Averages

    @Test func averageItemPriceDrivesTheAffordabilityHint() throws {
        let context = try makeContext()
        let trip = makeTrip(in: context, budgetPaise: 100_000)
        addItem("A", paise: 10_000, to: trip, in: context)
        addItem("B", paise: 20_000, to: trip, in: context)

        #expect(trip.averageItemPrice == Money(paise: 15_000))
        // ₹700 left ÷ ₹150 average = 4 more items
        #expect(trip.progress().affordableItemCount(averageItemPrice: trip.averageItemPrice) == 4)
    }

    @Test func emptyTripHasNoAverage() throws {
        let context = try makeContext()
        let trip = makeTrip(in: context)
        #expect(trip.averageItemPrice == .zero)
    }

    @Test("the average is per unit, not per line")
    func averageCountsQuantities() throws {
        let context = try makeContext()
        let trip = makeTrip(in: context, budgetPaise: 100_000)
        // One line, but four things in the cart: ₹240 across 4 units is ₹60 each.
        addItem("Curd cup", paise: 6_000, quantity: 4, to: trip, in: context)

        #expect(trip.spent == Money(paise: 24_000))
        #expect(trip.averageItemPrice == Money(paise: 6_000))
    }

    // MARK: Thresholds

    @Test("a trip escalates on the shopper's own thresholds, not the built-in ones")
    func progressHonoursCustomThresholds() throws {
        let context = try makeContext()
        let trip = makeTrip(in: context, budgetPaise: 100_000)
        addItem("A", paise: 60_000, to: trip, in: context) // 60%

        #expect(trip.progress().status == .comfortable, "60% is fine under the defaults")

        let settings = UserSettings.current(in: context)
        settings.warningThresholdPercent = 50
        settings.criticalThresholdPercent = 80

        #expect(
            trip.progress(thresholds: settings.thresholds).status == .warning,
            "60% is past a 50% warning line"
        )
    }

    // MARK: Settings

    @Test("settings are created once and reused")
    func settingsSingleton() throws {
        let context = try makeContext()
        let first = UserSettings.current(in: context)
        first.defaultBudget = Money(paise: 350_000)
        try context.save()

        let second = UserSettings.current(in: context)
        #expect(second.id == first.id)
        #expect(second.defaultBudget == Money(paise: 350_000))
        #expect(try context.fetchCount(FetchDescriptor<UserSettings>()) == 1)
    }

    @Test func settingsExposeThresholdsToCore() throws {
        let context = try makeContext()
        let settings = UserSettings.current(in: context)
        settings.warningThresholdPercent = 60
        settings.criticalThresholdPercent = 85

        let progress = BudgetProgress(
            spent: Money(paise: 65_000),
            ceiling: Money(paise: 100_000),
            thresholds: settings.thresholds
        )
        #expect(progress.status == .warning)
    }
}
