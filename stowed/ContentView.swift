import MapKit
import SwiftData
import SwiftUI

// Two ways to see your trips (decision 22): a scrolling stack, or a pile you swipe through.
// A phone that had wallet or fan saved falls back to the deck.
enum TripsView: String, CaseIterable {
    case stack, deck
    var title: String { rawValue.capitalized }
}

struct ContentView: View {
    private enum HomeTab: Identifiable {
        case map, trips
        var id: Self { self }
    }
    @State private var selectedTab = HomeTab.map
    @State private var creationSource: HomeTab?
    // Everything pushed in the Trips tab: a trip, then a bag. One path for both. A trip pushed
    // by a binding with bags pushed by value on top lost the first tap on a bag row and then
    // dropped the trip from the back stack (#103).
    @State private var tripsPath = NavigationPath()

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
    }
}

private struct TripsLibraryView: View {
    @Binding var path: NavigationPath
    let onAdd: () -> Void
    @Environment(\.modelContext) private var context
    @Query(sort: \Trip.createdAt, order: .reverse) private var trips: [Trip]
    // Swiping through the pack is the default library view (decision 27).
    @AppStorage("tripsView") private var view = TripsView.deck
    @AppStorage("dividerShape") private var dividerShape = DividerShape.ticket
    @State private var tripToDelete: Trip?
    @State private var deleteFailed = false
    // The deck's top card, shared with the fold panel.
    @State private var deckTop = 0

    // Most recent first, oldest last, in both views (decision 27).
    private var orderedTrips: [Trip] {
        trips.sorted { ($0.startDate ?? $0.createdAt) > ($1.startDate ?? $1.createdAt) }
    }

    var body: some View {
        NavigationStack(path: $path) {
            library
            // Fill the screen so the fade's reader below starts at the top safe-area edge. The
            // deck alone is shorter and sits centred, which would read an inset of zero.
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            // Its own reader, so a safe-area change redraws the fade, not the whole screen.
            .overlay(alignment: .top) {
                GeometryReader { NavigationBlurFade(topInset: $0.safeAreaInsets.top) }
                    // Out to the screen's side edges, so the fade does not stop in a hard line
                    // at the iPhone Duo's status rail (#117).
                    .ignoresSafeArea(edges: .horizontal)
                    .allowsHitTesting(false)
            }
            .navigationTitle("Trips")
            .toolbarBackground(.hidden, for: .navigationBar)
            .navigationDestination(for: Trip.self) { TripDetailView(trip: $0) }
            .toolbar {
                Menu("More", systemImage: "ellipsis") {
                    Picker("View", selection: $view) {
                        ForEach(TripsView.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                    Picker("Divider", selection: $dividerShape) {
                        ForEach(DividerShape.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                }
                Button("Add trip", systemImage: "plus", action: onAdd)
            }
            // Delete cascades to everything under the trip. Confirm first.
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
    }

    // The page's content: the empty state, or the cards with their panel on a folding phone.
    @ViewBuilder private var library: some View {
        if trips.isEmpty {
            ContentUnavailableView(
                "No trips yet",
                systemImage: "suitcase",
                description: Text("Tap + to plan your first one.")
            )
        } else {
            let ordered = orderedTrips
            // Deck: the card on top. Stack: the newest trip.
            let featured = ordered[view == .deck ? deckTop % ordered.count : 0]
            FoldSpread {
                TripSpreadPanel(trip: featured)
            } cards: {
                switch view {
                case .deck: DeckView(trips: ordered, topIndex: $deckTop) { card($0) }
                case .stack: stack(ordered)
                }
            }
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

// A frosted strip behind the title that fades out over the top of the cards.
// In: the height of the title bar (the top safe-area inset).
// Out: solid frost behind the bar, then a 72pt fade below it. It never takes touches.
private struct NavigationBlurFade: View {
    let topInset: CGFloat

    var body: some View {
        let fade: CGFloat = 72
        let height = topInset + fade
        Rectangle()
            .fill(.regularMaterial)
            .frame(height: height)
            .mask {
                LinearGradient(stops: [
                    .init(color: .white, location: 0),
                    .init(color: .white, location: topInset / height),
                    .init(color: .white.opacity(0.75), location: (topInset + fade * 0.3) / height),
                    .init(color: .white.opacity(0.25), location: (topInset + fade * 0.7) / height),
                    .init(color: .clear, location: 1)
                ], startPoint: .top, endPoint: .bottom)
            }
            .offset(y: -topInset)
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
                    Toggle("Dates", isOn: $hasDates)
                    if hasDates {
                        DatePicker("Start", selection: $startDate, displayedComponents: .date)
                        DatePicker("End", selection: $endDate, in: startDate..., displayedComponents: .date)
                    }
                }
                Section {
                    Button("Create trip", action: createTrip)
                        .disabled(trimmedName.isEmpty)
                }
            }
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
            endDate: hasDates ? endDate : nil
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
