import SwiftUI
import BudgetGuardCore

/// The always-visible header: what's left, how far along, and how loudly to worry.
/// Sized so the remaining amount is readable at arm's length in a moving cart.
struct BudgetGauge: View {
    let progress: BudgetProgress
    let averageItemPrice: Money

    private var status: BudgetStatus { progress.status }

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Label(status.headline, systemImage: status.symbolName)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(status.tint)
                Spacer()
                Text("\(progress.spent.formattedCompact) of \(progress.ceiling.formattedCompact)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .contentTransition(.numericText())
            }

            VStack(spacing: 4) {
                Text(headlineAmount)
                    .font(.system(size: 52, weight: .bold, design: .rounded))
                    .foregroundStyle(status.tint)
                    .contentTransition(.numericText())
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)

                Text(subtitle)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            ProgressView(value: progress.clampedFraction)
                .tint(status.tint)
                .scaleEffect(y: 2, anchor: .center)
                .animation(.smooth, value: progress.clampedFraction)
        }
        .padding()
        .background(status.tint.opacity(0.10), in: .rect(cornerRadius: 16))
        .animation(.smooth, value: status)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("budgetGauge")
        .accessibilityLabel(accessibilityDescription)
        .accessibilityValue(status.headline)
    }

    private var headlineAmount: String {
        progress.remaining.isNegative
            ? Money(paise: -progress.remaining.paise).formattedCompact
            : progress.remaining.formattedCompact
    }

    private var subtitle: String {
        if progress.remaining.isNegative {
            return "over your limit"
        }
        if let count = progress.affordableItemCount(averageItemPrice: averageItemPrice), count > 0 {
            return "left — about \(count) more item\(count == 1 ? "" : "s")"
        }
        return "left to spend"
    }

    private var accessibilityDescription: String {
        progress.remaining.isNegative
            ? "Over budget by \(headlineAmount). Spent \(progress.spent.formatted) of \(progress.ceiling.formatted)."
            : "\(headlineAmount) remaining of \(progress.ceiling.formatted)."
    }
}

#Preview("Comfortable") {
    BudgetGauge(
        progress: BudgetProgress(spent: Money(paise: 45_000), ceiling: Money(paise: 200_000)),
        averageItemPrice: Money(paise: 9_000)
    )
    .padding()
}

#Preview("Critical") {
    BudgetGauge(
        progress: BudgetProgress(spent: Money(paise: 195_000), ceiling: Money(paise: 200_000)),
        averageItemPrice: Money(paise: 9_000)
    )
    .padding()
}

#Preview("Over budget") {
    BudgetGauge(
        progress: BudgetProgress(spent: Money(paise: 234_500), ceiling: Money(paise: 200_000)),
        averageItemPrice: Money(paise: 9_000)
    )
    .padding()
}
