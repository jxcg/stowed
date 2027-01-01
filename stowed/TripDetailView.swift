import SwiftData
import SwiftUI

struct TripDetailView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.verticalSizeClass) private var heightClass
    let trip: Trip
    var onAddTrip: (() -> Void)?
    @State private var saving = false
    @State private var saveFailed = false
    @State private var bagToEdit: Bag?
    @State private var isAdding = false
    // Here, not in the form: opening an iPhone Duo rebuilds the form and would clear it (#146).
    @State private var bagName = ""
    @State private var bagToDelete: Bag?
    @State private var deleteFailed = false
    @State private var query = ""
    @State private var isStartingReturn = false
    @State private var openBag: Bag?
    @State private var itemName = ""
    @State private var isWide = false

    // Not on a Pro Max held sideways: it is wide but too short, and the bags would start off screen.
    private var fitsBagBeside: Bool { isWide && heightClass == .regular }

    var body: some View {
        Group {
            if !query.isEmpty {
                searchResults
            } else if #available(iOS 27.1, *), sizeClass == .regular {
                // A wide screen. On an open iPhone Duo the system keeps both parts clear of the fold.
                // Side by side there is room for a bag. Stacked, the trip itself needs both parts.
                ArrangementView {
                    if fitsBagBeside {
                        list(showsPicture: true, besideBag: true)
                    } else {
                        // No scrolling: the picture shrinks to leave room for the trip name.
                        picture.padding().frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    }
                } secondary: {
                    if fitsBagBeside { bagPane.padding(.leading, 8) } else { list(showsPicture: false) }
                }
                .arrangementViewStyle(.split)
            } else {
                list(showsPicture: true)
            }
        }
        // Width, not shape: the keyboard changes the height.
        .onGeometryChange(for: Bool.self) { $0.size.width > 700 } action: { isWide = $0 }
        .onChange(of: shownBag) { itemName = "" }
        .paperBackground()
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
        .sheet(isPresented: $isAdding, onDismiss: { bagName = "" }) { BagForm(trip: trip, bag: nil, name: $bagName) }
        // Re-import keeps every item; fresh expects nothing until you add or un-grey (decision 15).
        .confirmationDialog("Start the return check", isPresented: $isStartingReturn, titleVisibility: .visible) {
            Button("Re-import everything I packed") { trip.startReturn(reimport: true); context.saveNow() }
            Button("Start fresh") { trip.startReturn(reimport: false); context.saveNow() }
        } message: {
            Text("Re-import expects everything you packed to come home. Start fresh if it was all lost or replaced.")
        }
        .sheet(item: $bagToEdit, onDismiss: { bagName = "" }) { BagForm(trip: trip, bag: $0, name: $bagName) }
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
    var picture: some View {
        VStack(alignment: .leading, spacing: 8) {
            TripPrint(name: trip.name, caption: trip.startDate == nil ? nil : trip.archiveDates)
                .layoutPriority(-1)
            if onAddTrip != nil {
                Text(trip.name).font(.largeTitle.width(.expanded))
            }
            if let summary = trip.tripSummary {
                Text(summary).foregroundStyle(.quiet)
            }
        }
    }

    // The first bag until one is picked, and again if the picked one is deleted.
    var shownBag: Bag? { trip.bags.first { $0 == openBag } ?? trip.bags.first }

    @ViewBuilder var bagPane: some View {
        if trip.bags.isEmpty {
            ContentUnavailableView("No bags yet", systemImage: "suitcase")
        } else if trip.savedAt != nil {
            packedList(trip.bags)
        } else if let bag = shownBag {
            VStack(alignment: .leading, spacing: 0) {
                Text(bag.name).font(.title3.bold()).padding([.horizontal, .top])
                    .accessibilityAddTraits(.isHeader)
                BagDetailView(bag: bag, newName: $itemName).id(bag.id)
            }
        }
    }

    func list(showsPicture: Bool, besideBag: Bool = false) -> some View {
        List {
            if showsPicture {
                picture
                    // Short enough beside a bag to keep the main button on screen.
                    .frame(maxHeight: besideBag ? 190 : nil, alignment: .topLeading)
                    .padding(.bottom, 8)
                    .listRowInsets(EdgeInsets()).listRowBackground(Color.clear).listRowSeparator(.hidden)
            }
            if trip.savedAt == nil {
                bags(besideBag: besideBag)
            } else if !trip.bags.isEmpty && !besideBag {
                NavigationLink {
                    packedList(trip.bags).navigationTitle("What I packed")
                } label: {
                    Text("What I packed").font(.headline)
                }
                .listRowBackground(Color.clear)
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
                                .foregroundStyle(.quiet).monospacedDigit()
                            if progress.isComplete {
                                Image(systemName: "checkmark.seal.fill").foregroundStyle(Color.spark)
                                    .accessibilityLabel("Complete")
                            }
                        }
                    }
                } else if trip.itemCount > 0 && trip.savedAt == nil {
                    JourneyButton(title: "Start return check") { isStartingReturn = true }
                }
                if trip.savedAt != nil, let onAddTrip {
                    JourneyButton(title: "Start a new trip", action: onAddTrip)
                }
                Button {
                    if trip.savedAt == nil { saving = true } else { setSaved(nil) }
                } label: {
                    Text(trip.savedAt == nil ? "I’m back home" : "Reopen trip")
                        .font(.headline).frame(maxWidth: .infinity)
                }
            }
            .listRowBackground(Color.clear)
        }
    }

    func packedList(_ bags: [Bag]) -> some View {
        List(bags) { bag in
            Section(bag.name) {
                ForEach(bag.itemsInPackingOrder) { item in
                    VStack(alignment: .leading) {
                        Text("\(item.name) × \(item.quantity)")
                        if !item.note.isEmpty { Text(item.note).foregroundStyle(.quiet) }
                    }
                }
                .listRowBackground(Color.card)
            }
        }
        .paperBackground()
    }

    func setSaved(_ date: Date?) {
        let previous = trip.savedAt
        trip.savedAt = date
        do { try context.save() } catch {
            trip.savedAt = previous
            saveFailed = true
        }
    }

    func bags(besideBag: Bool) -> some View {
        Section {
            ForEach(trip.bags) { bag in
                let isShown = besideBag && bag == shownBag
                let label = HStack {
                    bag.icon(size: 36)
                    Text(bag.name).font(.headline)
                    Spacer()
                    Text("^[\(bag.items.reduce(0) { $0 + $1.quantity }) items](inflect: true)")
                        .font(.subheadline).foregroundStyle(.quiet)
                }
                Group {
                    if besideBag {
                        Button { openBag = bag } label: { label.contentShape(Rectangle()) }
                            .accessibilityAddTraits(isShown ? .isSelected : [])
                            .listRowSeparator(.hidden)
                    } else {
                        NavigationLink {
                            BagDetailView(bag: bag, newName: $itemName).navigationTitle(bag.name)
                                .onAppear { openBag = bag }
                        } label: { label }
                    }
                }
                .listRowBackground(Color.card.opacity(isShown ? 1 : 0).clipShape(.rect(cornerRadius: 12)))
                .swipeActions {
                    Button("Delete", systemImage: "trash", role: .destructive) { bagToDelete = bag }.tint(.red)
                    Button("Rename", systemImage: "pencil") { bagName = bag.name; bagToEdit = bag }.tint(.gray)
                }
            }
            if trip.bags.isEmpty {
                JourneyButton(title: "Add your first bag") { isAdding = true }
            }
        } header: {
            HStack {
                Text("My bags").font(.title3.bold())
                Spacer()
                if onAddTrip != nil && !trip.bags.isEmpty {
                    Button { isAdding = true } label: {
                        Text("Add bag").frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
                    }
                }
            }
        }
        .listRowBackground(Color.clear)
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
                        if trip.savedAt == nil {
                            BagDetailView(bag: bag, newName: $itemName).navigationTitle(bag.name)
                                .onAppear { openBag = bag }
                        }
                        else { packedList([bag]).navigationTitle("What I packed") }
                    } label: {
                        HStack {
                            VStack(alignment: .leading) {
                                Text(item.name)
                                if !item.note.isEmpty { Text(item.note).font(.caption).foregroundStyle(.quiet) }
                            }
                            Spacer()
                            bag.icon(size: 26)
                            Text(bag.name).fontWeight(.semibold)
                        }
                    }
                    .listRowBackground(Color.card)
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
    @Binding var name: String
    @State private var emoji: String
    @State private var lastGuess: String
    @AppStorage("showIcons") private var showIcons = false

    init(trip: Trip, bag: Bag?, name: Binding<String>) {
        self.trip = trip
        self.bag = bag
        _name = name
        let guess = bag == nil ? EmojiGuess.guess(for: name.wrappedValue, fallback: "") : ""
        _emoji = State(initialValue: bag?.emoji ?? guess)
        _lastGuess = State(initialValue: guess)
    }

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationStack {
            Form {
                HStack {
                    if showIcons { EmojiField(emoji: $emoji, name: name, fallback: EmojiGuess.bagFallback) }
                    TextField("Bag name", text: $name)
                        .onChange(of: name) { _, new in
                            // Only overwrite our own guess. Anything the user typed stays, and so
                            // does a saved icon they can't see changing.
                            guard bag == nil || showIcons else { return }
                            let guess = EmojiGuess.guess(for: new, fallback: "")
                            if emoji.isEmpty || emoji == lastGuess { emoji = guess }
                            lastGuess = guess
                        }
                }
                .listRowBackground(Color.card)
            }
            .paperBackground()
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
