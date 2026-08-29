import Foundation
import SwiftData
import BudgetGuardCore

/// Single-row settings model. Kept in SwiftData rather than `UserDefaults` so it rides along
/// when sync arrives on the roadmap.
@Model
final class UserSettings {
    var id: UUID = UUID()
    var defaultBudgetPaise: Int = 200_000            // ₹2,000 — a typical weekly trip
    var warningThresholdPercent: Int = 75
    var criticalThresholdPercent: Int = 95
    var modifiedAt: Date = Date()

    init() {
        self.id = UUID()
    }
}

extension UserSettings {
    var defaultBudget: Money {
        get { Money(paise: defaultBudgetPaise) }
        set { defaultBudgetPaise = newValue.paise; modifiedAt = .now }
    }

    var thresholds: BudgetThresholds {
        BudgetThresholds(
            warning: Decimal(warningThresholdPercent) / 100,
            critical: Decimal(criticalThresholdPercent) / 100
        )
    }

    /// Fetches the settings row, creating it on first launch.
    static func current(in context: ModelContext) -> UserSettings {
        let existing = try? context.fetch(FetchDescriptor<UserSettings>())
        if let settings = existing?.first { return settings }

        let settings = UserSettings()
        context.insert(settings)
        return settings
    }
}
