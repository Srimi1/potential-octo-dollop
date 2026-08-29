import Foundation
import SwiftData

enum ModelContainerFactory {
    static let schema = Schema([
        Trip.self,
        LineItem.self,
        Store.self,
        UserSettings.self,
    ])

    /// True when the app is being launched purely as a host for the unit-test bundle.
    /// Such a launch gets a throwaway container: the tests build their own, and letting the
    /// host open the real store just races the test process for the same file.
    private static var isRunningTests: Bool {
        NSClassFromString("XCTestCase") != nil
    }

    /// UI tests pass `-uitesting` so each run starts from an empty cart instead of inheriting
    /// whatever trip the previous run left on disk.
    private static var isUITesting: Bool {
        ProcessInfo.processInfo.arguments.contains("-uitesting")
    }

    /// The on-disk container the app runs against.
    static func live() -> ModelContainer {
        if isRunningTests || isUITesting, let scratch = try? inMemory() { return scratch }

        do {
            return try ModelContainer(
                for: schema,
                configurations: ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
            )
        } catch {
            // A container that won't open means the store is unreadable — there is no
            // meaningful degraded mode for a data-backed app, so fail loudly in development
            // rather than silently losing the shopper's trip.
            fatalError("Could not open the Budget Guard data store: \(error)")
        }
    }

    /// In-memory container for tests and SwiftUI previews.
    static func inMemory() throws -> ModelContainer {
        try ModelContainer(
            for: schema,
            configurations: ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        )
    }
}
