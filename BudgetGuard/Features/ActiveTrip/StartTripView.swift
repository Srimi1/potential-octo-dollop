import SwiftUI
import SwiftData
import BudgetGuardCore

/// The one screen before shopping starts: name the ceiling, walk in.
struct StartTripView: View {
    @Environment(\.modelContext) private var context

    @State private var budgetText = ""
    @State private var tripName = ""
    @FocusState private var budgetFieldFocused: Bool

    private var parsedBudget: Money? {
        guard let money = Money(input: budgetText), money.paise > 0 else { return nil }
        return money
    }

    var body: some View {
        VStack(spacing: 32) {
            Spacer()

            VStack(spacing: 12) {
                Image(systemName: "cart.fill")
                    .font(.system(size: 48))
                    .foregroundStyle(.tint)
                Text("What's your limit today?")
                    .font(.title2.weight(.semibold))
                Text("Log items as you drop them in the cart and watch what's left.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
            }

            VStack(spacing: 16) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text("₹")
                        .font(.system(size: 44, weight: .light))
                        .foregroundStyle(.secondary)
                    TextField("2000", text: $budgetText)
                        .font(.system(size: 56, weight: .semibold, design: .rounded))
                        .keyboardType(.decimalPad)
                        .focused($budgetFieldFocused)
                        .fixedSize()
                        .accessibilityIdentifier("budgetField")
                        .accessibilityLabel("Budget for this trip, in rupees")
                }

                TextField("Trip name (optional)", text: $tripName)
                    .textFieldStyle(.roundedBorder)
                    .textInputAutocapitalization(.words)
                    .padding(.horizontal, 40)
            }

            Spacer()

            Button {
                startTrip()
            } label: {
                Text("Start shopping")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(parsedBudget == nil)
            .padding(.horizontal)
        }
        .padding(.bottom, 24)
        .navigationTitle("New trip")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if budgetText.isEmpty {
                let settings = UserSettings.current(in: context)
                budgetText = String(describing: settings.defaultBudget.decimal)
            }
            budgetFieldFocused = true
        }
    }

    private func startTrip() {
        guard let budget = parsedBudget else { return }
        let name = tripName.trimmingCharacters(in: .whitespacesAndNewlines)
        let trip = Trip(
            name: name.isEmpty ? Self.defaultName(for: .now) : name,
            budget: budget
        )
        context.insert(trip)
        budgetFieldFocused = false
    }

    /// "Saturday shop" reads better in a history list than a bare timestamp.
    static func defaultName(for date: Date) -> String {
        let weekday = date.formatted(.dateTime.weekday(.wide))
        return "\(weekday) shop"
    }
}

#Preview {
    NavigationStack {
        StartTripView()
    }
    .modelContainer(try! ModelContainerFactory.inMemory())
}
