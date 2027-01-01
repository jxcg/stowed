import SwiftUI

// Only the top trip needs a full card. The layers behind it are plain steel edges.
struct DeckView<Card: View>: View {
    let trips: [Trip]
    @Binding var topIndex: Int
    @ViewBuilder let card: (Trip) -> Card

    var body: some View {
        let order = deckDrawOrder(count: trips.count, top: topIndex, limit: 5)
        if let index = order.first {
            VStack(spacing: 6) {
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

                DeckDots(count: trips.count, index: $topIndex)
                    .frame(height: 44)
            }
            .padding()
        }
    }
}

// For a large deck, show the trip that just went under as the last visible edge.
func deckDrawOrder(count: Int, top: Int, limit: Int) -> [Int] {
    guard count > 0, limit > 0 else { return [] }
    let start = top % count
    var drawn = (0..<min(count, limit)).map { (start + $0) % count }
    if count > limit { drawn[limit - 1] = (start + count - 1) % count }
    return drawn
}

private struct DeckDots: UIViewRepresentable {
    let count: Int
    @Binding var index: Int

    func makeUIView(context: Context) -> UIPageControl {
        let dots = UIPageControl()
        dots.hidesForSinglePage = true
        dots.currentPageIndicatorTintColor = .ink
        dots.pageIndicatorTintColor = .quiet.withAlphaComponent(0.4)
        dots.accessibilityLabel = "Trips"
        dots.addAction(UIAction { [weak dots] _ in
            if let dots { index = dots.currentPage }
        }, for: .valueChanged)
        return dots
    }

    func updateUIView(_ dots: UIPageControl, context: Context) {
        dots.numberOfPages = count
        dots.currentPage = index % count
    }
}
