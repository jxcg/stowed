import SwiftData
import SwiftUI

struct TripDetailView: View {
    @Environment(\.modelContext) private var context
    let trip: Trip
    var onAddTrip: (() -> Void)?
    @State private var saving = false
    @State private var saveFailed = false
    @State private var bagToEdit: Bag?
    @State private var isAdding = false
    @State private var bagToDelete: Bag?
    @State private var deleteFailed = false
    @State private var query = ""
    @State private var isStartingReturn = false

    var body: some View {
        Group {
            if !query.isEmpty {
                searchResults
            } else {
                List {
                    VStack(alignment: .leading, spacing: 8) {
                        TripPrint(name: trip.name)
                        if onAddTrip != nil {
                            Text(trip.name).font(.largeTitle.width(.expanded))
                        }
                        if trip.startDate != nil {
                            Text(trip.archiveDates + " · " + trip.archiveNights).foregroundStyle(.secondary)
                        }
                        if trip.savedAt != nil { Text("Back home").foregroundStyle(.secondary) }
                    }
                    .padding(.bottom, 8)
                    .listRowInsets(EdgeInsets()).listRowBackground(Color.clear).listRowSeparator(.hidden)
                    if trip.savedAt == nil {
                        bags
                    } else if !trip.bags.isEmpty {
                        NavigationLink("What I packed") {
                            packedList(trip.bags)
                        }
                    }
                    Section {
                        if trip.hasStartedReturn {
                            let progress = trip.returnProgress
                            NavigationLink {
                                ReturnView(trip: trip)
                            } label: {
                                HStack {
                                    Text("Return check")
                                    Spacer()
                                    Text("\(progress.confirmed) / \(progress.expected)")
                                        .foregroundStyle(.secondary).monospacedDigit()
                                    if progress.isComplete {
                                        Image(systemName: "checkmark.seal.fill").foregroundStyle(Color.accentColor)
                                            .accessibilityLabel("Complete")
                                    }
                                }
                            }
                        } else if trip.itemCount > 0 && trip.savedAt == nil {
                            Button("Start return check", systemImage: "airplane.arrival") { isStartingReturn = true }
                        }
                        if trip.savedAt == nil {
                            Button("I’m back home") { saving = true }
                        } else if let onAddTrip {
                            Button("Start a new trip", action: onAddTrip)
                        }
                        if trip.savedAt != nil {
                            Button("Reopen trip") { setSaved(nil) }
                        }
                    }
                }
            }
        }
        .navigationTitle(onAddTrip == nil ? trip.name : "Stowed")
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Find an item")
        .confirmationDialog("Save your keepsake?", isPresented: $saving, titleVisibility: .visible) {
            Button("Save keepsake") { setSaved(.now) }
        } message: {
            Text("Your packing list stays with this trip. You can reopen it later.")
        }
        .alert("Couldn’t save trip", isPresented: $saveFailed) { Button("OK") {} }
        .toolbar {
            // In the toolbar, not the list: a trip with no bags has no list to hold a row.
            NavigationLink {
                TripPlansView(trip: trip)
            } label: {
                Label("Plans", systemImage: "calendar")
            }
            if onAddTrip == nil && trip.savedAt == nil {
                Button("Add bag", systemImage: "plus") { isAdding = true }
            }
        }
        .sheet(isPresented: $isAdding) { BagForm(trip: trip, bag: nil) }
        // Re-import keeps every item; fresh expects nothing until you add or un-grey (decision 15).
        .confirmationDialog("Start the return check", isPresented: $isStartingReturn, titleVisibility: .visible) {
            Button("Re-import everything I packed") { trip.startReturn(reimport: true); context.saveNow() }
            Button("Start fresh") { trip.startReturn(reimport: false); context.saveNow() }
        } message: {
            Text("Re-import expects everything you packed to come home. Start fresh if it was all lost or replaced.")
        }
        .sheet(item: $bagToEdit) { BagForm(trip: trip, bag: $0) }
        .confirmationDialog(
            "Delete \(bagToDelete?.name ?? "bag")?",
            isPresented: Binding(get: { bagToDelete != nil }, set: { if !$0 { bagToDelete = nil } }),
            titleVisibility: .visible,
            presenting: bagToDelete
        ) { bag in
            Button("Delete", role: .destructive) { deleteFailed = !context.deleteNow(bag) }
        } message: { bag in
            Text("Its \(bag.items.count) items go with it.")
        }
        .alert("Couldn’t delete", isPresented: $deleteFailed) {
            Button("OK", role: .cancel) { }
        } message: {
            Text("Nothing was removed. Please try again.")
        }
    }
}

private extension TripDetailView {
    func packedList(_ bags: [Bag]) -> some View {
        List(bags) { bag in
            Section(bag.name) {
                ForEach(bag.itemsInPackingOrder) { item in
                    VStack(alignment: .leading) {
                        Text("\(item.name) × \(item.quantity)")
                        if !item.note.isEmpty { Text(item.note).foregroundStyle(.secondary) }
                    }
                }
            }
        }.navigationTitle("What I packed")
    }

    func setSaved(_ date: Date?) {
        let previous = trip.savedAt
        trip.savedAt = date
        do { try context.save() } catch {
            trip.savedAt = previous
            saveFailed = true
        }
    }

    var bags: some View {
        Section("My bags") {
            ForEach(trip.bags) { bag in
                NavigationLink { BagDetailView(bag: bag) } label: {
                    HStack {
                        Text(bag.emoji)
                        Text(bag.name)
                        Spacer()
                        Text("\(bag.items.reduce(0) { $0 + $1.quantity })").foregroundStyle(.secondary)
                    }
                }
                .swipeActions {
                    Button("Delete", systemImage: "trash", role: .destructive) { bagToDelete = bag }
                    Button("Rename", systemImage: "pencil") { bagToEdit = bag }
                }
            }
            if onAddTrip != nil || trip.bags.isEmpty {
                Button(trip.bags.isEmpty ? "Add your first bag" : "Add bag", systemImage: "plus") { isAdding = true }
            }
        }
    }

    // The bag IS the answer. Bold it. Tap opens that bag.
    @ViewBuilder var searchResults: some View {
        let matches = trip.items(matching: query)
            .sorted { ($0.bag?.name ?? "", $0.name) < ($1.bag?.name ?? "", $1.name) }
        if matches.isEmpty {
            ContentUnavailableView.search(text: query)
        } else {
            List(matches) { item in
                if let bag = item.bag {
                    NavigationLink {
                        if trip.savedAt == nil { BagDetailView(bag: bag) }
                        else { packedList([bag]) }
                    } label: {
                        HStack {
                            VStack(alignment: .leading) {
                                Text("\(item.emoji) \(item.name)")
                                if !item.note.isEmpty { Text(item.note).font(.caption).foregroundStyle(.secondary) }
                            }
                            Spacer()
                            Text("\(bag.emoji) \(bag.name)").fontWeight(.semibold)
                        }
                    }
                }
            }
        }
    }
}

// Add or rename a bag. bag == nil means add.
private struct BagForm: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    let trip: Trip
    let bag: Bag?
    @State private var name: String
    @State private var emoji: String
    @State private var lastGuess = ""

    init(trip: Trip, bag: Bag?) {
        self.trip = trip
        self.bag = bag
        _name = State(initialValue: bag?.name ?? "")
        _emoji = State(initialValue: bag?.emoji ?? "")
    }

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationStack {
            Form {
                HStack {
                    EmojiField(emoji: $emoji, placeholder: EmojiGuess.bagFallback)
                    TextField("Bag name", text: $name)
                        .onChange(of: name) { _, new in
                            // Only overwrite our own guess. Anything the user typed stays.
                            let guess = EmojiGuess.guess(for: new, fallback: "")
                            if emoji.isEmpty || emoji == lastGuess { emoji = guess }
                            lastGuess = guess
                        }
                }
            }
            .navigationTitle(bag == nil ? "New bag" : "Rename bag")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save(); dismiss() }.disabled(trimmedName.isEmpty)
                }
            }
        }
    }

    private func save() {
        let finalEmoji = emoji.isEmpty ? EmojiGuess.bagFallback : emoji
        if let bag {
            bag.name = trimmedName
            bag.emoji = finalEmoji
        } else {
            trip.bags.append(Bag(name: trimmedName, emoji: finalEmoji))
        }
        context.saveNow()
    }
}
