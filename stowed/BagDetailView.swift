import SwiftData
import SwiftUI

// The bag list IS the packed list (decision 12). Rows with a stepper and a note (decision 17).
struct BagDetailView: View {
    @Environment(\.modelContext) private var context
    let bag: Bag
    @State private var newName = ""
    @State private var itemToEdit: Item?
    @State private var deleteFailed = false
    @FocusState private var addFieldFocused: Bool

    private var trimmedNewName: String { newName.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        List {
            if bag.items.isEmpty {
                ContentUnavailableView(
                    "Nothing packed yet",
                    systemImage: "tshirt",
                    description: Text("Type below and hit return. Keep going.")
                )
                .listRowSeparator(.hidden)
            } else {
                ForEach(bag.itemsInPackingOrder) { item in
                    ItemRow(item: item) { itemToEdit = item }
                        .swipeActions {
                            Button("Delete", systemImage: "trash", role: .destructive) { deleteFailed = !context.deleteNow(item) }.tint(.red)
                            if item.returning {
                                Button("Not returning", systemImage: "arrow.uturn.left.circle") { item.returning = false; context.saveNow() }.tint(.gray)
                            } else {
                                Button("Returning", systemImage: "arrow.uturn.right.circle") { item.returning = true; context.saveNow() }.tint(.gray)
                            }
                        }
                }
            }

            // Add row never goes away. Twenty items = twenty returns. No sheet.
            Section {
                HStack {
                    PackingIcon(name: newName)
                    TextField("Add item", text: $newName)
                        .focused($addFieldFocused)
                        .submitLabel(.done)
                        .onSubmit(addItem)
                    Button("Add", action: addItem).disabled(trimmedNewName.isEmpty)
                }
            }
        }
        .navigationTitle(bag.name)
        .sheet(item: $itemToEdit) { ItemForm(item: $0) }
        .alert("Couldn’t delete", isPresented: $deleteFailed) {
            Button("OK", role: .cancel) { }
        } message: {
            Text("Nothing was removed. Please try again.")
        }
    }

    private func addItem() {
        guard !trimmedNewName.isEmpty else { return }
        // Same name again = +1, not a duplicate row. addedAt is set in Item.init.
        bag.add(trimmedNewName, emoji: EmojiGuess.guess(for: trimmedNewName, fallback: EmojiGuess.itemFallback))
        context.saveNow()
        newName = ""
        addFieldFocused = true
    }
}

// Icon | name + note | count | −/+. Tap the text to edit.
private struct ItemRow: View {
    @Environment(\.modelContext) private var context
    let item: Item
    let onTap: () -> Void
    var body: some View {
        HStack {
            if item.bag?.trip?.hasStartedReturn == true, item.returning {
                Button {
                    item.toggleReturnConfirmed()
                    context.saveNow()
                } label: {
                    Image(systemName: item.isReturnConfirmed ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(item.isReturnConfirmed ? Color.accentColor : Color.secondary)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(item.isReturnConfirmed ? "Uncheck \(item.name)" : "Confirm \(item.name)")
            }
            Button(action: onTap) {
                HStack {
                    item.icon(size: 30).saturation(item.returning ? 1 : 0)
                    VStack(alignment: .leading) {
                        Text(item.name)
                        if !item.note.isEmpty {
                            Text(item.note).font(.caption).foregroundStyle(.secondary)
                        }
                        if !item.returning {
                            Text("Not returning").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .tint(item.returning ? .primary : .secondary)

            Stepper("\(item.quantity)", value: Binding(
                get: { item.quantity },
                set: { item.changeQuantity(by: $0 - item.quantity) }
            ), in: 1...99)
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .fixedSize()
        }
        .onChange(of: item.quantity) { context.saveNow() }
    }
}

// Rename, note, emoji, or move to another bag in the same trip.
private struct ItemForm: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    let item: Item
    @State private var name: String
    @State private var note: String
    @State private var emoji: String
    @State private var bag: Bag?
    @AppStorage("showIcons") private var showIcons = false

    init(item: Item) {
        self.item = item
        _name = State(initialValue: item.name)
        _note = State(initialValue: item.note)
        _emoji = State(initialValue: item.emoji)
        _bag = State(initialValue: item.bag)
    }

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var bagsInTrip: [Bag] { item.bag?.trip?.bags ?? [] }

    var body: some View {
        NavigationStack {
            Form {
                HStack {
                    if showIcons { EmojiField(emoji: $emoji, name: name, fallback: EmojiGuess.itemFallback) }
                    TextField("Item name", text: $name)
                }
                TextField("Note, e.g. 1x white, 3x black", text: $note)
                if bagsInTrip.count > 1 {
                    Picker("Bag", selection: $bag) {
                        ForEach(bagsInTrip) { candidate in
                            Text(showIcons ? "\(candidate.emoji) \(candidate.name)" : candidate.name).tag(Optional(candidate))
                        }
                    }
                }
            }
            .navigationTitle("Edit item")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        item.name = trimmedName
                        item.note = note.trimmingCharacters(in: .whitespacesAndNewlines)
                        item.emoji = emoji.isEmpty ? EmojiGuess.itemFallback : emoji
                        if let bag, bag !== item.bag { item.bag = bag }
                        context.saveNow()
                        dismiss()
                    }
                    .disabled(trimmedName.isEmpty)
                }
            }
        }
    }
}
