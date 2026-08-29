import SwiftUI
import SwiftData
import BudgetGuardCore

struct SettingsView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var defaultBudgetText = ""
    @State private var warningPercent = 75.0
    @State private var criticalPercent = 95.0

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LabeledContent("Default budget") {
                        TextField("2000", text: $defaultBudgetText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                    }
                } footer: {
                    Text("Pre-filled when you start a new trip.")
                }

                Section {
                    LabeledContent("Warn at") {
                        Text("\(Int(warningPercent))%")
                            .foregroundStyle(.orange)
                    }
                    // The ranges overlap, so each slider pushes the other rather than letting
                    // the form display an impossible pair that save() would silently rewrite.
                    Slider(value: $warningPercent, in: 50...90, step: 5)
                        .onChange(of: warningPercent) { _, new in
                            criticalPercent = max(criticalPercent, new + 1)
                        }

                    LabeledContent("Alarm at") {
                        Text("\(Int(criticalPercent))%")
                            .foregroundStyle(.red)
                    }
                    Slider(value: $criticalPercent, in: 80...99, step: 1)
                        .onChange(of: criticalPercent) { _, new in
                            warningPercent = min(warningPercent, new - 1)
                        }
                } header: {
                    Text("Warning thresholds")
                } footer: {
                    Text("The total turns amber, then red, as you approach your limit.")
                }

                Section {
                    LabeledContent("Prices include GST", value: "Yes — MRP")
                        .foregroundStyle(.secondary)
                } footer: {
                    Text("Indian shelf prices are the maximum retail price and already include tax, so Budget Guard adds nothing at checkout.")
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        save()
                        dismiss()
                    }
                }
            }
            .onAppear(perform: load)
        }
    }

    private func load() {
        let settings = UserSettings.current(in: context)
        defaultBudgetText = String(describing: settings.defaultBudget.decimal)
        warningPercent = Double(settings.warningThresholdPercent)
        criticalPercent = Double(settings.criticalThresholdPercent)
    }

    private func save() {
        let settings = UserSettings.current(in: context)
        if let budget = Money(input: defaultBudgetText), budget.paise > 0 {
            settings.defaultBudget = budget
        }
        // The sliders keep themselves ordered as they move, so what was on screen is what
        // gets stored — no silent correction here.
        settings.warningThresholdPercent = Int(warningPercent)
        settings.criticalThresholdPercent = Int(criticalPercent)
        settings.modifiedAt = .now
    }
}

#Preview {
    SettingsView()
        .modelContainer(try! ModelContainerFactory.inMemory())
}
