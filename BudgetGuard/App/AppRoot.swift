import SwiftUI
import SwiftData

/// Routes straight to whichever trip is in progress. A shopper opening the app mid-aisle
/// should land on their running total, not on a menu.
struct AppRoot: View {
    @Environment(\.modelContext) private var context

    @Query(
        filter: #Predicate<Trip> { $0.statusRaw == "active" },
        sort: \Trip.startedAt,
        order: .reverse
    )
    private var activeTrips: [Trip]

    @State private var showingSettings = false

    var body: some View {
        NavigationStack {
            Group {
                if let trip = activeTrips.first {
                    ActiveTripView(trip: trip)
                } else {
                    StartTripView()
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Settings", systemImage: "gearshape") {
                        showingSettings = true
                    }
                }
            }
            .sheet(isPresented: $showingSettings) {
                SettingsView()
            }
        }
    }
}

#Preview {
    AppRoot()
        .modelContainer(try! ModelContainerFactory.inMemory())
}
