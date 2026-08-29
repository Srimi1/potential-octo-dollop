import SwiftUI
import SwiftData
import BudgetGuardCore

/// The screen the shopper lives on: running total on top, cart below, add button under the thumb.
struct ActiveTripView: View {
    @Bindable var trip: Trip

    @Environment(\.modelContext) private var context

    /// The shopper's own escalation thresholds. Read here and threaded into `progress` —
    /// without this the Settings sliders would have no effect on anything.
    @Query private var settings: [UserSettings]

    @State private var showingEntrySheet = false
    @State private var showingCompleteConfirmation = false
    @State private var lastStatus: BudgetStatus = .comfortable
    @State private var undoableItem: LineItem?

    private var thresholds: BudgetThresholds {
        settings.first?.thresholds ?? .default
    }

    private var progress: BudgetProgress {
        trip.progress(thresholds: thresholds)
    }

    var body: some View {
        VStack(spacing: 0) {
            BudgetGauge(progress: progress, averageItemPrice: trip.averageItemPrice)
                .padding(.horizontal)
                .padding(.bottom, 12)

            itemList

            addButton
        }
        .navigationTitle(trip.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button("Finish") { showingCompleteConfirmation = true }
            }
        }
        .sheet(isPresented: $showingEntrySheet) {
            ManualEntrySheet(itemNumber: trip.itemCount + 1) { draft in
                add(draft)
            }
        }
        .confirmationDialog(
            "Finish this trip?",
            isPresented: $showingCompleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("Finish trip") { trip.complete() }
            Button("Keep shopping", role: .cancel) {}
        } message: {
            Text("You spent \(trip.spent.formatted) of \(trip.budget.formatted).")
        }
        .overlay(alignment: .bottom) { undoToast }
        .onAppear { lastStatus = progress.status }
    }

    // MARK: Pieces

    @ViewBuilder
    private var itemList: some View {
        if trip.itemCount == 0 {
            ContentUnavailableView {
                Label("Cart is empty", systemImage: "cart")
            } description: {
                Text("Add the first thing you put in the cart.")
            }
            .frame(maxHeight: .infinity)
        } else {
            List {
                ForEach(trip.sortedItems) { item in
                    LineItemRow(item: item)
                }
                .onDelete(perform: delete)
            }
            .listStyle(.plain)
        }
    }

    private var addButton: some View {
        Button {
            showingEntrySheet = true
        } label: {
            Label("Add item", systemImage: "plus.circle.fill")
                .font(.headline)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .padding()
        .background(.bar)
    }

    /// A misread or fat-fingered price should cost one tap to undo, never a trip to the
    /// item list. This is also the safety net that lets Phase 3 auto-add high-confidence scans.
    @ViewBuilder
    private var undoToast: some View {
        if let item = undoableItem {
            HStack {
                Text("Added \(item.name) · \(item.lineTotal.formattedCompact)")
                    .font(.subheadline)
                Spacer()
                Button("Undo") {
                    remove(item)
                    undoableItem = nil
                }
                .font(.subheadline.weight(.semibold))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(.regularMaterial, in: .capsule)
            .shadow(radius: 8, y: 2)
            .padding(.horizontal)
            .padding(.bottom, 92)
            .transition(.move(edge: .bottom).combined(with: .opacity))
            .task(id: item.id) {
                try? await Task.sleep(for: .seconds(4))
                guard !Task.isCancelled else { return }
                withAnimation { undoableItem = nil }
            }
        }
    }

    // MARK: Actions

    private func add(_ draft: ManualEntrySheet.DraftItem) {
        let item: LineItem
        if let rate = draft.perKgRate, let grams = draft.grams {
            item = LineItem(
                name: draft.name,
                perKgRate: rate,
                grams: grams,
                quantity: draft.quantity
            )
        } else {
            item = LineItem(name: draft.name, price: draft.price, quantity: draft.quantity)
        }

        item.trip = trip
        context.insert(item)
        trip.touch()

        BudgetHaptics.itemAdded()
        withAnimation { undoableItem = item }
        announceEscalation()
    }

    private func delete(at offsets: IndexSet) {
        let items = trip.sortedItems
        for index in offsets {
            remove(items[index])
        }
    }

    private func remove(_ item: LineItem) {
        if undoableItem?.id == item.id { undoableItem = nil }
        trip.detach(item)
        context.delete(item)
        lastStatus = progress.status
    }

    /// Buzzes only when the trip crosses *into* a worse state, so the shopper can feel the
    /// warning without looking at the screen.
    private func announceEscalation() {
        let status = progress.status
        defer { lastStatus = status }
        guard status != lastStatus, status.isEscalation else { return }
        BudgetHaptics.escalated(to: status)
    }
}

// MARK: - Row

private struct LineItemRow: View {
    let item: LineItem

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(item.name)
                    .font(.body)
                if let subtitle {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            Text(item.lineTotal.formattedCompact)
                .font(.body.weight(.medium))
                .monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }

    /// How the line total was arrived at — the weight and rate, the quantity multiplier, or
    /// both. Nil for a plain single item, whose price already speaks for itself.
    private var subtitle: String? {
        let multiplier = item.quantity > 1
            ? "\(item.quantity) × \(item.price.formattedCompact)"
            : nil

        switch (item.weightDescription, multiplier) {
        case let (weight?, multiplier?): return "\(weight) · \(multiplier)"
        case let (weight?, nil): return weight
        case let (nil, multiplier?): return multiplier
        case (nil, nil): return nil
        }
    }
}

#Preview {
    let container = try! ModelContainerFactory.inMemory()
    let trip = Trip(name: "Saturday shop", budget: Money(paise: 200_000))
    container.mainContext.insert(trip)
    for (name, paise) in [("Atta 5kg", 26_500), ("Milk", 3_300), ("Tomatoes", 4_800)] {
        let item = LineItem(name: name, price: Money(paise: paise))
        item.trip = trip
        container.mainContext.insert(item)
    }
    return NavigationStack {
        ActiveTripView(trip: trip)
    }
    .modelContainer(container)
}
