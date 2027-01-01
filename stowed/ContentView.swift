import MapKit
import SwiftData
import SwiftUI

enum TripsView: String, CaseIterable {
    case journey, stack, deck
    var title: String { rawValue.capitalized }
}

struct ContentView: View {
    private enum HomeTab: Identifiable {
        case map, trips
        var id: Self { self }
    }
    @State private var selectedTab = HomeTab.trips
    @State private var creationSource: HomeTab?
    // Everything pushed in the Trips tab: a trip, then a bag. One path for both. A trip pushed
    // by a binding with bags pushed by value on top lost the first tap on a bag row and then
    // dropped the trip from the back stack (#103).
    @State private var tripsPath = NavigationPath()
    @Environment(\.verticalSizeClass) private var heightClass
    @State private var isWide = false

    var body: some View {
        TabView(selection: $selectedTab) {
            Tab("Map", systemImage: "map", value: HomeTab.map) {
                NavigationStack {
                    Map()
                        .ignoresSafeArea()
                        .navigationTitle("Stowed")
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ToolbarItem(placement: .topBarTrailing) {
                                Button("Add trip", systemImage: "plus") { creationSource = .map }
                            }
                        }
                }
            }
            Tab("Trips", systemImage: "suitcase.rolling", value: HomeTab.trips) {
                TripsLibraryView(path: $tripsPath) { creationSource = .trips }
            }
        }
        .sheet(item: $creationSource) { source in
            TripForm(allowsDates: source == .trips) { trip in
                selectedTab = .trips
                tripsPath = NavigationPath([trip])
            }
        }
        // Width, not shape: the keyboard changes the height.
        .onGeometryChange(for: Bool.self) { $0.size.width > 700 } action: { isWide = $0 }
        .environment(\.fitsTwoHalves, isWide && heightClass == .regular)
        // Ember: ink for text and controls, spark only for what is done.
        .tint(.ink)
        .foregroundStyle(.ink)
    }
}

private struct TripsLibraryView: View {
    private enum Destination { case archive }
    @Binding var path: NavigationPath
    let onAdd: () -> Void
    @Environment(\.scenePhase) private var scenePhase
    @State private var today = Date.now
    @Environment(\.modelContext) private var context
    @Query(sort: \Trip.createdAt, order: .reverse) private var trips: [Trip]
    @AppStorage("tripsView") private var view = TripsView.journey
    @AppStorage("dividerShape") private var dividerShape = DividerShape.ticket
    @AppStorage("showIcons") private var showIcons = false
    @State private var tripToDelete: Trip?
    @State private var deleteFailed = false
    // The deck's top card, shared with the glance beside it.
    @State private var deckTop = 0
    @Environment(\.fitsTwoHalves) private var fitsTwoHalves

    // Most recent first, oldest last, in both views (decision 27).
    private var orderedTrips: [Trip] {
        trips.sorted { ($0.startDate ?? $0.createdAt) > ($1.startDate ?? $1.createdAt) }
    }

    var body: some View {
        NavigationStack(path: $path) {
            library
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .paperBackground()
            .navigationTitle(view == .journey ? "Stowed" : "Trips")
            .navigationDestination(for: Trip.self) { TripDetailView(trip: $0) }
            .navigationDestination(for: Destination.self) { _ in
                TripArchive(trips: orderedTrips) { tripToDelete = $0 }
            }
            .toolbar {
                if !trips.isEmpty {
                    NavigationLink(value: Destination.archive) {
                        Label("All trips", systemImage: "rectangle.stack")
                    }
                }
                Menu("More", systemImage: "ellipsis") {
                    Toggle("Show icons", isOn: $showIcons)
                    Picker("View", selection: $view) {
                        ForEach(TripsView.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                    if view != .journey {
                        Picker("Divider", selection: $dividerShape) {
                            ForEach(DividerShape.allCases, id: \.self) { Text($0.title).tag($0) }
                        }
                    }
                }
                Button("Add trip", systemImage: "plus", action: onAdd)
            }
        }
        .onChange(of: scenePhase) { _, phase in if phase == .active { today = .now } }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
            today = .now
        }
        .confirmationDialog(
            "Delete \(tripToDelete?.name ?? "trip")?",
            isPresented: Binding(get: { tripToDelete != nil }, set: { if !$0 { tripToDelete = nil } }),
            titleVisibility: .visible,
            presenting: tripToDelete
        ) { trip in
            Button("Delete", role: .destructive) { deleteFailed = !context.deleteNow(trip) }
        } message: { _ in
            Text("Its bags, items, and plans go with it.")
        }
        .alert("Couldn’t delete", isPresented: $deleteFailed) {
            Button("OK", role: .cancel) { }
        } message: {
            Text("Nothing was removed. Please try again.")
        }
    }

    // The page's content: the empty state, or the cards, with a trip at a glance beside them on an open iPhone Duo.
    @ViewBuilder private var library: some View {
        if trips.isEmpty {
            ScrollView {
                VStack(spacing: 16) {
                    TripPrint(name: "Lake District", caption: "A weekend away")
                    Text("Where are you going?").font(.title2.weight(.semibold).width(.expanded))
                        .padding(.top, 14)
                    Text("Pack by bag, find what you need and check it all before you head home.")
                        .foregroundStyle(.quiet).padding(.horizontal, 10)
                    JourneyButton(title: "Create a trip", action: onAdd).padding(.top, 18)
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: 520).padding(20)
            }
        } else if view == .journey, let trip = Trip.featured(in: trips, today: today) {
            TripDetailView(trip: trip, onAddTrip: onAdd).id(trip.id)
        } else {
            let ordered = orderedTrips
            // Deck: the card on top. Stack: the newest trip.
            let featured = ordered[view == .deck ? deckTop % ordered.count : 0]
            cards(ordered)
                .besideGlance(of: featured, fits: fitsTwoHalves, showsName: true)
        }
    }

    @ViewBuilder private func cards(_ ordered: [Trip]) -> some View {
        switch view {
        case .deck: DeckView(trips: ordered, topIndex: $deckTop) { card($0) }
        case .stack, .journey: stack(ordered)
        }
    }

    // Every trip is a tall card in a vertical stack (decision 18).
    private func stack(_ ordered: [Trip]) -> some View {
        ScrollView {
            LazyVStack(spacing: 16) {
                ForEach(ordered) { card($0) }
            }
            .padding(.horizontal, 22)
            .padding()
        }
    }

    private func card(_ trip: Trip) -> some View {
        TripCardFlip(trip: trip, onEdit: { path.append(trip) }) {
            Button { path.append(trip) } label: {
                TripCard(trip: trip)
            }
            .buttonStyle(.plain)
        }
        // A card as wide as a large iPhone and no wider. Without the cap it fills the iPhone
        // Duo's inner display and, at its fixed shape, grows taller than the screen (#115).
        .frame(maxWidth: 364)
        .contextMenu {
            Button("Delete", systemImage: "trash", role: .destructive) { tripToDelete = trip }
        }
    }
}

// Map starts with just a name. The library also offers presets and optional dates.
private struct TripForm: View {
    let allowsDates: Bool
    let onCreate: (Trip) -> Void
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Trip.createdAt, order: .reverse) private var previous: [Trip]
    @State private var name = ""
    @State private var hasDates = false
    @State private var startDate = Date.now
    @State private var endDate = Date.now
    @State private var saveFailed = false

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationStack {
            Form {
                Group {
                    TextField("Trip name", text: $name)
                    if allowsDates {
                        // One tap for the usual places; the field stays editable.
                        ScrollView(.horizontal) {
                            HStack {
                                ForEach(TripPresets.suggestions(previous: previous.map(\.name)), id: \.self) { preset in
                                    Button(preset) { name = preset }.buttonStyle(.bordered)
                                }
                            }
                        }
                        .scrollIndicators(.hidden)
                        .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 0))
                        // Ink is nearly white in the dark, which hides the switch's white knob.
                        Toggle("Dates", isOn: $hasDates).tint(.gray)
                        if hasDates {
                            DatePicker("Start", selection: $startDate, displayedComponents: .date)
                                .onChange(of: startDate) { _, start in endDate = max(start, endDate) }
                            DatePicker("End", selection: $endDate, in: startDate..., displayedComponents: .date)
                        }
                        TripPrint(name: trimmedName, caption: trimmedName.isEmpty ? nil : trimmedName)
                            .listRowBackground(Color.clear)
                            .listRowInsets(EdgeInsets())
                    }
                }
                .listRowBackground(Color.card)
                Section {
                    JourneyButton(title: "Create trip", action: createTrip)
                        .disabled(trimmedName.isEmpty)
                }
            }
            .paperBackground()
            .navigationTitle("Where to?")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
            .alert("Couldn’t create trip", isPresented: $saveFailed) {
                Button("OK", role: .cancel) { }
            } message: {
                Text("Your trip wasn’t saved. Please try again.")
            }
        }
    }

    private func createTrip() {
        let trip = Trip(
            name: trimmedName,
            startDate: hasDates ? startDate : nil,
            endDate: hasDates ? max(startDate, endDate) : nil
        )
        context.insert(trip)
        do {
            try context.save()
            onCreate(trip)
            dismiss()
        } catch {
            context.delete(trip)
            saveFailed = true
        }
    }
}
