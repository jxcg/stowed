import SwiftUI

// Only the top trip needs a full card. The layers behind it are plain steel edges.
struct DeckView<Card: View>: View {
    let trips: [Trip]
    @Binding var topIndex: Int
    @ViewBuilder let card: (Trip) -> Card

    var body: some View {
        let order = deckDrawOrder(count: trips.count, top: topIndex, limit: 5)
        if let index = order.first {
            VStack(spacing: 16) {
                card(trips[index])
                    // A new trip always starts on its front, even after swiping from Quick view.
                    .id(trips[index].id)
                    .background {
                        ForEach(order.indices.dropFirst().reversed(), id: \.self) { depth in
                            RoundedRectangle(cornerRadius: 22)
                                .fill(Color(white: 0.92 - Double(depth) * 0.05))
                                .overlay {
                                    RoundedRectangle(cornerRadius: 22)
                                        .fill(trips[order[depth]].cardPalette.metalFinish.ridge.opacity(0.14))
                                }
                                .scaleEffect(x: 1 - CGFloat(depth) * 0.04, y: 1, anchor: .top)
                                .offset(y: -CGFloat(depth) * 9)
                                .allowsHitTesting(false)
                        }
                    }
                    .padding(.horizontal, 22)
                    .padding(.top, 40)
                    // A swipe must cancel the front button's tap.
                    .highPriorityGesture(
                        DragGesture(minimumDistance: 24).onEnded { value in
                            let delta = value.translation
                            guard trips.count > 1, abs(delta.width) > 44,
                                  abs(delta.width) > abs(delta.height) else { return }
                            topIndex = (index + 1) % trips.count
                        }
                    )

                if trips.count > 1 {
                    DeckDots(count: trips.count, index: index) { topIndex = $0 }
                } else {
                    Color.clear.frame(height: 22)
                }
            }
            .padding()
        }
    }
}

// Which trips to draw, by their position in the list.
// In: how many trips there are, which one is on top (any whole number; it wraps round), and
// how many cards can be drawn.
// Out: positions, top card first. If the pack is bigger than the limit, the last one drawn is
// the card just before the top in the list: the one that went under most recently.
func deckDrawOrder(count: Int, top: Int, limit: Int) -> [Int] {
    guard count > 0, limit > 0 else { return [] }
    let start = top % count
    // Only the cards drawn are looked up, so a big pack costs no more than a small one.
    var drawn = (0..<min(count, limit)).map { (start + $0) % count }
    if count > limit { drawn[limit - 1] = (start + count - 1) % count }
    return drawn
}

// The dots under the pack, like a photo pager.
// In: how many trips there are, which one is on top, and what to call when you pick another.
// Out: up to nine dots, the current one larger. Tap a dot, or drag along them, to move.
private struct DeckDots: View {
    let count: Int
    let index: Int
    let move: (Int) -> Void

    // Where this drag began, and the dot under it. Keyed by the touch-down point so a drag the
    // system cancelled (no onEnded) cannot leak its anchor into the next one.
    @State private var gestureStart: (at: CGPoint, dot: Int)?

    private static let window = 9

    // Which dots to draw: up to nine, centred on the current trip where possible.
    private var range: Range<Int> {
        guard count > Self.window else { return 0..<count }
        let start = min(max(0, index - Self.window / 2), count - Self.window)
        return start..<(start + Self.window)
    }

    var body: some View {
        GeometryReader { geometry in
            HStack(spacing: 0) {
                ForEach(range, id: \.self) { dot in
                    let here = dot == index
                    // Dots shrink toward the ends, so the run looks like it continues past them.
                    let edge = min(dot - range.lowerBound, range.upperBound - 1 - dot)
                    Circle()
                        .fill(here ? Color.primary : Color.secondary.opacity(0.4))
                        .frame(width: here ? 8 : max(3, 6 - CGFloat(max(0, 1 - edge)) * 2),
                               height: here ? 8 : max(3, 6 - CGFloat(max(0, 1 - edge)) * 2))
                        .frame(width: DeckDotTrack.pitch)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let track = DeckDotTrack(count: count, visible: range, width: geometry.size.width)
                        // Remember the dot the drag started on. Moving changes which dots are
                        // drawn, so measuring from the finger's current spot would drift.
                        if gestureStart?.at != value.startLocation {
                            gestureStart = (value.startLocation, track.index(at: value.startLocation.x))
                        }
                        let start = gestureStart?.dot ?? index
                        move(Int(track.position(from: start, translation: value.translation.width).rounded()))
                    }
                    .onEnded { _ in gestureStart = nil }
            )
        }
        .frame(height: 22)
        .accessibilityLabel("Trip \(index + 1) of \(count)")
        .accessibilityAdjustableAction { direction in
            move(direction == .increment ? min(count - 1, index + 1) : max(0, index - 1))
        }
    }
}

// Turns finger positions on the dots into trips. Every dot gets the same 15pt slot, so the
// spots you touch don't move when the current dot grows.
struct DeckDotTrack {
    static let pitch: CGFloat = 15
    let count: Int
    let visible: Range<Int>
    let width: CGFloat

    // In: where you touched, across the dots' width.
    // Out: the trip under that spot, or the nearest drawn one if you touched past either end.
    func index(at x: CGFloat) -> Int {
        let firstCenter = (width - CGFloat(visible.count) * Self.pitch) / 2 + Self.pitch / 2
        let slot = Int(((x - firstCenter) / Self.pitch).rounded())
        return min(visible.upperBound - 1, max(visible.lowerBound, visible.lowerBound + slot))
    }

    // In: the trip the drag started on, and how far the finger has moved since.
    // Out: where that lands, one trip per 15pt and kept within the first and last trip.
    // It can fall between two trips; the caller rounds it.
    func position(from start: Int, translation: CGFloat) -> Double {
        min(Double(count - 1), max(0, Double(start) + Double(translation / Self.pitch)))
    }
}
