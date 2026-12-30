import Foundation
import SwiftUI
import Testing
@testable import stowed

@Suite struct DeckTests {
    @MainActor
    @Test(arguments: zip(["wallet", "fan", "stack", "deck"],
                         [TripsView.deck, .deck, .stack, .deck]))
    func savedLayoutKeepsSupportedChoicesOrFallsBackToDeck(saved: String, expected: TripsView) throws {
        let suite = UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(saved, forKey: "tripsView")

        let selection = AppStorage(wrappedValue: TripsView.deck, "tripsView", store: defaults)
        #expect(selection.wrappedValue == expected)

        selection.wrappedValue = .stack
        #expect(defaults.string(forKey: "tripsView") == "stack")
        let restored = AppStorage(wrappedValue: TripsView.deck, "tripsView", store: defaults)
        #expect(restored.wrappedValue == .stack)
    }

    // A small pack draws every card, top first, wrapping round.
    @Test func smallPackDrawsEveryCard() {
        #expect(deckDrawOrder(count: 3, top: 1, limit: 5) == [1, 2, 0])
        #expect(deckDrawOrder(count: 1, top: 7, limit: 5) == [0])
        #expect(deckDrawOrder(count: 0, top: 0, limit: 5) == [])
    }

    // A big pack draws the next four, then the card that went under last at the bottom.
    @Test func bigPackShowsTheCardThatWentUnderLast() {
        #expect(deckDrawOrder(count: 8, top: 0, limit: 5) == [0, 1, 2, 3, 7])
        #expect(deckDrawOrder(count: 8, top: 3, limit: 5) == [3, 4, 5, 6, 2])
        #expect(deckDrawOrder(count: 8, top: 11, limit: 5) == [3, 4, 5, 6, 2])
    }
}
