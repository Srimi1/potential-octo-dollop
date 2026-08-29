import SwiftUI
import BudgetGuardCore

/// The primary way items enter the cart: price field already focused, one thumb, ~3 seconds.
/// Scanning (Phase 3) is an accelerator layered on top of this — never a replacement.
struct ManualEntrySheet: View {
    /// Suggested name when the shopper doesn't bother typing one ("Item 7").
    let itemNumber: Int
    let onAdd: (DraftItem) -> Void

    @Environment(\.dismiss) private var dismiss

    @State private var mode: EntryMode = .price
    @State private var priceText = ""
    @State private var rateText = ""
    @State private var gramsText = ""
    @State private var name = ""
    @State private var quantity = 1

    @FocusState private var focusedField: Field?

    private enum Field: Hashable { case price, rate, grams }

    enum EntryMode: String, CaseIterable {
        case price = "Price"
        /// Loose produce sold by weight — a large share of an Indian grocery trip.
        case weight = "By weight"
    }

    /// What the sheet hands back. A plain value type so the sheet never touches SwiftData.
    struct DraftItem {
        var name: String
        var price: Money
        var quantity: Int
        var perKgRate: Money?
        var grams: Int?
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Entry mode", selection: $mode) {
                        ForEach(EntryMode.allCases, id: \.self) { mode in
                            Text(mode.rawValue).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }

                switch mode {
                case .price:
                    priceSection
                case .weight:
                    weightSection
                }

                Section {
                    TextField(defaultName, text: $name)
                        .textInputAutocapitalization(.words)
                    Stepper("Quantity: \(quantity)", value: $quantity, in: 1...99)
                } header: {
                    Text("Optional")
                }
            }
            .navigationTitle("Add item")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") { add() }
                        .disabled(resolvedPrice == nil)
                        .fontWeight(.semibold)
                }
            }
            .onAppear { focusedField = mode == .price ? .price : .rate }
            .onChange(of: mode) { _, newMode in
                focusedField = newMode == .price ? .price : .rate
            }
        }
        .presentationDetents([.medium, .large])
    }

    // MARK: Sections

    private var priceSection: some View {
        Section {
            LabeledContent("Price") {
                TextField("0", text: $priceText)
                    .keyboardType(.decimalPad)
                    .focused($focusedField, equals: .price)
                    .multilineTextAlignment(.trailing)
                    .font(.system(.title2, design: .rounded, weight: .semibold))
                    .accessibilityIdentifier("priceField")
                    .accessibilityLabel("Item price in rupees")
            }
        } footer: {
            if quantity > 1, let price = resolvedPrice {
                Text("Line total: \((price * quantity).formatted)")
            }
        }
    }

    private var weightSection: some View {
        Section {
            LabeledContent("Rate per kg") {
                TextField("0", text: $rateText)
                    .keyboardType(.decimalPad)
                    .focused($focusedField, equals: .rate)
                    .multilineTextAlignment(.trailing)
                    .accessibilityIdentifier("rateField")
                    .accessibilityLabel("Price per kilogram in rupees")
            }
            LabeledContent("Weight (grams)") {
                TextField("0", text: $gramsText)
                    .keyboardType(.numberPad)
                    .focused($focusedField, equals: .grams)
                    .multilineTextAlignment(.trailing)
                    .accessibilityIdentifier("gramsField")
                    .accessibilityLabel("Weight in grams")
            }
        } footer: {
            if let price = resolvedPrice {
                // Must show what will actually land in the cart. Weight mode is the one case
                // where the shopper cannot check the figure in their head, so quoting the
                // unit price while adding `quantity` of them would be the worst place to be
                // off by a factor.
                Text(
                    quantity > 1
                        ? "Costs \((price * quantity).formatted) (\(quantity) × \(price.formatted))"
                        : "Costs \(price.formatted)"
                )
                .font(.callout.weight(.medium))
                .foregroundStyle(.primary)
            } else {
                Text("Enter the shelf rate and the weight from the scale sticker.")
            }
        }
    }

    // MARK: Derived values

    private var defaultName: String { "Item \(itemNumber)" }

    private var parsedRate: Money? {
        guard let rate = Money(input: rateText), rate.paise > 0 else { return nil }
        return rate
    }

    private var parsedGrams: Int? {
        guard let grams = Int(gramsText.trimmingCharacters(in: .whitespaces)), grams > 0 else {
            return nil
        }
        return grams
    }

    /// The unit price the item will be stored with, whichever mode produced it.
    private var resolvedPrice: Money? {
        switch mode {
        case .price:
            guard let price = Money(input: priceText), price.paise > 0 else { return nil }
            return price
        case .weight:
            guard let rate = parsedRate, let grams = parsedGrams else { return nil }
            return rate.forGrams(grams)
        }
    }

    private func add() {
        guard let price = resolvedPrice else { return }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        onAdd(
            DraftItem(
                name: trimmed.isEmpty ? defaultName : trimmed,
                price: price,
                quantity: quantity,
                perKgRate: mode == .weight ? parsedRate : nil,
                grams: mode == .weight ? parsedGrams : nil
            )
        )
        dismiss()
    }
}

#Preview {
    Color.clear.sheet(isPresented: .constant(true)) {
        ManualEntrySheet(itemNumber: 7) { _ in }
    }
}
