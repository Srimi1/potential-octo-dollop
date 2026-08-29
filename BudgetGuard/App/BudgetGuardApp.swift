import SwiftUI
import SwiftData

@main
struct BudgetGuardApp: App {
    private let container = ModelContainerFactory.live()

    var body: some Scene {
        WindowGroup {
            AppRoot()
        }
        .modelContainer(container)
    }
}
