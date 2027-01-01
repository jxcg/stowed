import SwiftUI

// The extra half of an open iPhone Duo (#148): the whole trip at a glance, beside the same
// screen the closed phone shows. In: the trip. Out: countdown, plans by day, every bag's items.
struct TripGlance: View {
    let trip: Trip
    // Only where the other half shows several trips.
    var showsName = false

    var body: some View {
        let bags = trip.bags.filter { !$0.items.isEmpty }
        // From today on, unless the trip is a keepsake.
        let today = PlanDay().key(for: .now)
        let plans = trip.planSections.filter { trip.savedAt != nil || ($0.day ?? today) >= today }
        if bags.isEmpty && plans.isEmpty && trip.startDate == nil {
            ContentUnavailableView(
                "Your trip at a glance",
                systemImage: "suitcase",
                description: Text("Plans and everything you pack show up here.").foregroundStyle(.quiet)
            )
        } else {
            List {
                Group {
                    if showsName { Text(trip.name).font(.largeTitle.width(.expanded)) }
                    if trip.startDate != nil { Text(trip.countdown()).font(.title2.width(.expanded)) }
                }
                .listRowBackground(Color.clear).listRowSeparator(.hidden)
                ForEach(plans) { section in
                    Section {
                        ForEach(section.plans) { PlanRow(plan: $0) }.listRowBackground(Color.card)
                    } header: {
                        PlanHeading(section: section)
                    }
                }
                ForEach(bags) { bag in
                    Section(bag.name) {
                        ForEach(bag.itemsInPackingOrder) { item in
                            LabeledContent(item.name, value: "\(item.quantity)")
                        }
                        .listRowBackground(Color.card)
                    }
                }
            }
        }
    }
}

extension View {
    // Puts the glance on the left and this screen on the right, when both fit.
    @ViewBuilder func besideGlance(of trip: Trip?, fits: Bool, showsName: Bool = false) -> some View {
        if #available(iOS 27.1, *), fits, let trip {
            ArrangementView { TripGlance(trip: trip, showsName: showsName).padding(.trailing, 8) } secondary: { self }.arrangementViewStyle(.split)
        } else {
            self
        }
    }
}

extension EnvironmentValues {
    // True when two phone-sized halves fit side by side: an open iPhone Duo held wide.
    // Not a Pro Max held sideways, which is wide but too short. Set by ContentView.
    @Entry var fitsTwoHalves = false
}
