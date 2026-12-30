import SwiftUI

// Quick view swaps the front for the packing list without keeping the artwork underneath.
struct TripCardFlip<Front: View>: View {
    let trip: Trip
    let onEdit: () -> Void
    @ViewBuilder let front: () -> Front
    @State private var turned = false

    var body: some View {
        Group {
            if turned {
                PackedBack(trip: trip)
            } else {
                front()
            }
        }
        .overlay(alignment: .bottomTrailing) {
            HStack(spacing: 10) {
                control(turned ? "arrow.uturn.backward" : "list.bullet",
                        label: turned ? "Back to the card" : "Quick view") { turned.toggle() }
                control("pencil", label: "Edit trip", action: onEdit)
            }
            .padding(14)
        }
    }

    private func control(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(turned ? Color.primary : Color(white: 0.15))
                .frame(width: 44, height: 44)
                .background(turned ? Color(.tertiarySystemBackground) : Color.white.opacity(0.75), in: Circle())
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

// The back of the card: what is in each bag, scrollable, with the return state where there is one.
private struct PackedBack: View {
    let trip: Trip

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 2) {
                Text(trip.name.uppercased())
                    .font(.system(size: 15, weight: .semibold).width(.expanded))
                    .lineLimit(2)
                Text("^[\(trip.bags.count) bags](inflect: true) · ^[\(trip.itemCount) items](inflect: true)")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 18)
            .padding(.top, 18)
            .padding(.bottom, 12)

            if trip.itemCount == 0 {
                Text("Nothing packed yet")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 14) {
                        ForEach(trip.bags) { bag in
                            if !bag.items.isEmpty {
                                LazyVStack(alignment: .leading, spacing: 6) {
                                    Text("\(bag.emoji) \(bag.name)")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(.secondary)
                                    ForEach(bag.itemsInPackingOrder) { item in
                                        row(item)
                                    }
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 18)
                }
                .scrollIndicators(.hidden)
                .padding(.bottom, 72)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 22))
        .overlay {
            RoundedRectangle(cornerRadius: 22).strokeBorder(.primary.opacity(0.14))
        }
        .aspectRatio(0.72, contentMode: .fit)
    }

    private func row(_ item: Item) -> some View {
        HStack(spacing: 8) {
            Text(item.emoji).saturation(item.returning ? 1 : 0)
            Text(item.name).font(.subheadline).lineLimit(1)
            if item.quantity > 1 {
                Text("×\(item.quantity)").font(.caption).foregroundStyle(.secondary).monospacedDigit()
            }
            Spacer(minLength: 0)
            if trip.hasStartedReturn, item.returning {
                Image(systemName: item.isReturnConfirmed ? "checkmark.circle.fill" : "circle")
                    .font(.caption)
                    .foregroundStyle(item.isReturnConfirmed ? Color.accentColor : Color.secondary)
            }
        }
        .opacity(item.returning ? 1 : 0.5)
    }
}
