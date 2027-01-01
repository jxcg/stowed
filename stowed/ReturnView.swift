import SwiftData
import SwiftUI

// The only verification pass (decision 15). Tiles, tap to tick (decision 17). No finish, no lock.
// Unticked is plain on purpose: "not looked at yet", never "missing".
struct ReturnView: View {
    let trip: Trip
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.fitsTwoHalves) private var fitsTwoHalves

    var body: some View {
        let progress = trip.returnProgress
        Group {
            if #available(iOS 27.1, *), sizeClass == .regular {
                // Room for both ways to check. Side by side, the tiles stay on the right, as on a
                // closed phone. Stacked, the buttons go below the fold, near your hands.
                let next = ReturnStandView(trip: trip)
                    .environment(\.horizontalSizeClass, .compact).environment(\.fitsTwoHalves, false)
                ArrangementView {
                    if fitsTwoHalves { next } else { ReturnTiles(trip: trip) }
                } secondary: {
                    if fitsTwoHalves { ReturnTiles(trip: trip) } else { next }
                }
                .arrangementViewStyle(.split)
            } else {
                ReturnTiles(trip: trip)
                    .sensoryFeedback(.success, trigger: progress.confirmed)
                    .toolbar {
                        // A destination link, like the link that pushed this screen. A value link from
                        // here does not push; #113 moves the whole stack to value links.
                        NavigationLink {
                            ReturnStandView(trip: trip)
                                .navigationTitle("One at a time")
                                .navigationBarTitleDisplayMode(.inline)
                        } label: {
                            Label("One at a time", systemImage: "rectangle.split.1x2")
                        }
                    }
            }
        }
        .paperBackground()
        .navigationTitle("Return check")
        .navigationSubtitle("\(progress.confirmed) / \(progress.expected)")
    }
}

// Every item, by bag. Also the left half beside "One at a time" on an open iPhone Duo.
struct ReturnTiles: View {
    let trip: Trip

    private let columns = [GridItem(.adaptive(minimum: 88), spacing: 12)]

    var body: some View {
        let progress = trip.returnProgress
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 20) {
                if progress.isComplete {
                    Label("Everything's accounted for. Safe travels home.", systemImage: "checkmark.seal.fill")
                        .font(.headline)
                        .foregroundStyle(Color.spark)
                }
                if progress.expected == 0 {
                    ContentUnavailableView(
                        "Nothing expected home",
                        systemImage: "checklist",
                        description: Text("Long press a greyed item to mark it returning, or add something new.").foregroundStyle(.quiet)
                    )
                }
                ForEach(trip.bags) { bag in
                    if !bag.items.isEmpty {
                        HStack {
                            bag.icon(size: 32)
                            Text(bag.name).font(.headline)
                        }
                        LazyVGrid(columns: columns, spacing: 12) {
                            ForEach(bag.itemsInPackingOrder) { item in
                                ItemTile(item: item)
                            }
                        }
                    }
                }
            }
            .padding()
        }
    }
}

// Icon, name, count badge. Tap ticks. Long press for not-returning and quantity.
private struct ItemTile: View {
    @Environment(\.modelContext) private var context
    let item: Item
    @ScaledMetric(relativeTo: .subheadline) private var minHeight = 52.0

    private var badge: String? {
        if item.returnQuantity != nil { return "\(item.quantityComingHome)/\(item.quantity)" }
        return item.quantity > 1 ? "\(item.quantity)" : nil
    }

    var body: some View {
        VStack(spacing: 4) {
            item.icon(size: 48)
            Text(item.name).font(.subheadline).lineLimit(1).minimumScaleFactor(0.75)
        }
        // Without an icon the name alone is too short to tap, and would sit under the tick.
        .frame(maxWidth: .infinity, minHeight: minHeight)
        .padding(.vertical, 12)
        .background(item.isReturnConfirmed ? Color.spark.opacity(0.15) : Color.card,
                    in: RoundedRectangle(cornerRadius: 14))
        .overlay(alignment: .topTrailing) {
            if let badge {
                Text(badge).font(.caption2).monospacedDigit()
                    .padding(.horizontal, 6).padding(.vertical, 2)
                    .background(.thinMaterial, in: Capsule())
                    .padding(6)
            }
        }
        .overlay(alignment: .topLeading) {
            if item.isReturnConfirmed {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.spark).padding(6)
            }
        }
        .saturation(item.returning ? 1 : 0)
        .opacity(item.returning ? 1 : 0.5)
        .scaleEffect(item.isReturnConfirmed ? 1 : 0.96)
        .animation(.bouncy, value: item.isReturnConfirmed)
        .contentShape(RoundedRectangle(cornerRadius: 14))
        .onTapGesture {
            guard item.returning else { return }
            item.toggleReturnConfirmed()
            context.saveNow()
        }
        .contextMenu {
            if item.returning {
                // Keeps the tick, like the bag list does: switch it back and it is still confirmed.
                Button("Not returning", systemImage: "arrow.uturn.left.circle") { item.returning = false; context.saveNow() }
                if item.quantity > 1 {
                    Button("One fewer coming home", systemImage: "minus.circle") {
                        item.returnQuantity = max(1, item.quantityComingHome - 1)
                        context.saveNow()
                    }
                    .disabled(item.quantityComingHome <= 1)
                    if item.returnQuantity != nil {
                        Button("All \(item.quantity) coming home", systemImage: "arrow.counterclockwise") {
                            item.returnQuantity = nil
                            context.saveNow()
                        }
                    }
                }
            } else {
                Button("Returning", systemImage: "arrow.uturn.right.circle") { item.returning = true; context.saveNow() }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue(item.returning ? (item.isReturnConfirmed ? "Confirmed" : "Not yet verified") : "Not returning")
        .accessibilityAddTraits(.isButton)
    }
}
