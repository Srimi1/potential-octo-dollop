import SwiftUI
import UIKit
import BudgetGuardCore

extension BudgetStatus {
    /// The one place status maps to colour. Everything — gauge, totals, Live Activity in
    /// Phase 2 — reads from here so the escalation reads identically everywhere.
    var tint: Color {
        switch self {
        case .comfortable: .green
        case .warning: .orange
        case .critical: .red
        case .overBudget: .red
        }
    }

    var headline: String {
        switch self {
        case .comfortable: "On track"
        case .warning: "Getting close"
        case .critical: "Almost at your limit"
        case .overBudget: "Over budget"
        }
    }

    var symbolName: String {
        switch self {
        case .comfortable: "checkmark.circle.fill"
        case .warning: "exclamationmark.triangle.fill"
        case .critical: "exclamationmark.triangle.fill"
        case .overBudget: "xmark.octagon.fill"
        }
    }
}

/// Haptics for budget escalation.
///
/// Only *upward* transitions fire — removing an item to get back under the line should feel
/// like relief, not another alarm. The generators are recreated per call rather than held:
/// feedback happens seconds apart here, so the prepare-and-reuse optimisation buys nothing.
enum BudgetHaptics {
    static func escalated(to status: BudgetStatus) {
        switch status {
        case .comfortable:
            break
        case .warning:
            UINotificationFeedbackGenerator().notificationOccurred(.warning)
        case .critical:
            UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
        case .overBudget:
            UINotificationFeedbackGenerator().notificationOccurred(.error)
        }
    }

    static func itemAdded() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }
}
