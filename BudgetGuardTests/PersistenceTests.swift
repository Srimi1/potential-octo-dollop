import Testing
import Foundation
import SwiftData
import BudgetGuardCore
@testable import BudgetGuard

/// Verifies a trip actually survives the process going away — the in-memory model tests
/// cannot catch a schema that fails to round-trip through a real store file.
@MainActor
@Suite("On-disk persistence")
struct PersistenceTests {

    /// A container backed by a real file in a fresh temporary directory.
    private func makeDiskContainer(at url: URL) throws -> ModelContainer {
        try ModelContainer(
            for: ModelContainerFactory.schema,
            configurations: ModelConfiguration(url: url)
        )
    }

    @Test("a trip and its items reload after the app is killed and relaunched")
    func tripSurvivesRelaunch() throws {
        let directory = URL.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        let storeURL = directory.appending(path: "budgetguard.store")
        let tripID: UUID

        // First launch: shopping in progress.
        do {
            let container = try makeDiskContainer(at: storeURL)
            let context = ModelContext(container)

            let trip = Trip(name: "Saturday shop", budget: Money(paise: 200_000))
            context.insert(trip)
            tripID = trip.id

            let atta = LineItem(name: "Atta 5kg", price: Money(paise: 26_500))
            atta.trip = trip
            context.insert(atta)

            let tomatoes = LineItem(name: "Tomatoes", perKgRate: Money(paise: 4_750), grams: 730)
            tomatoes.trip = trip
            context.insert(tomatoes)

            try context.save()
        }

        // Second launch: a brand-new container over the same file, as after a force-quit.
        let container = try makeDiskContainer(at: storeURL)
        let context = ModelContext(container)

        let active = try context.fetch(
            FetchDescriptor<Trip>(predicate: #Predicate { $0.statusRaw == "active" })
        )

        #expect(active.count == 1)
        let recovered = try #require(active.first)
        #expect(recovered.id == tripID)
        #expect(recovered.name == "Saturday shop")
        #expect(recovered.budget == Money(paise: 200_000))
        #expect(recovered.itemCount == 2)
        #expect(recovered.spent == Money(paise: 29_968))   // ₹265.00 + ₹34.68

        // The weight item's inputs must survive too, or the row can't render or be edited.
        let produce = try #require(recovered.sortedItems.first { $0.captureMethod == .weight })
        #expect(produce.perKgRate == Money(paise: 4_750))
        #expect(produce.grams == 730)
        #expect(produce.weightDescription == "730 g @ ₹47.50/kg")
    }

    @Test("settings written in one launch are read back in the next")
    func settingsSurviveRelaunch() throws {
        let directory = URL.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        let storeURL = directory.appending(path: "budgetguard.store")

        do {
            let context = ModelContext(try makeDiskContainer(at: storeURL))
            let settings = UserSettings.current(in: context)
            settings.defaultBudget = Money(paise: 350_000)
            settings.warningThresholdPercent = 60
            try context.save()
        }

        let context = ModelContext(try makeDiskContainer(at: storeURL))
        let settings = UserSettings.current(in: context)

        #expect(settings.defaultBudget == Money(paise: 350_000))
        #expect(settings.warningThresholdPercent == 60)
        // Reading must not have created a second row.
        #expect(try context.fetchCount(FetchDescriptor<UserSettings>()) == 1)
    }
}
