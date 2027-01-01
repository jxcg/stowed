import SwiftUI

// Name in, emoji out (decision 9). Longest keyword wins, so "camera bag" beats "bag".
// English only. Wrong guess? The user taps the emoji and picks their own.
enum EmojiGuess {
    static let bagFallback = "🧳"
    static let itemFallback = "📦"

    // English keyword list. Add words as real names show up.
    private static let keywords: [(String, String)] = [
        // Bags
        ("suitcase", "🧳"), ("luggage", "🧳"), ("carry-on", "🧳"), ("carry on", "🧳"),
        ("backpack", "🎒"), ("rucksack", "🎒"), ("daypack", "🎒"),
        ("handbag", "👜"), ("purse", "👛"), ("tote", "👜"), ("clutch", "👛"),
        ("briefcase", "💼"), ("laptop bag", "💼"), ("camera bag", "📷"),
        ("duffel", "🛍️"), ("duffle", "🛍️"), ("gym bag", "🛍️"), ("pocket", "👖"),
        // Documents and money
        ("passport", "🛂"), ("ticket", "🎫"), ("boarding", "🎫"), ("wallet", "👛"),
        ("cash", "💵"), ("card", "💳"), ("key", "🔑"), ("id", "🪪"), ("licence", "🪪"), ("license", "🪪"),
        // Electronics
        ("charger", "🔌"), ("cable", "🔌"), ("adapter", "🔌"), ("plug", "🔌"),
        ("phone", "📱"), ("laptop", "💻"), ("ipad", "📱"), ("tablet", "📱"),
        ("headphone", "🎧"), ("earbud", "🎧"), ("airpod", "🎧"), ("camera", "📷"),
        ("kindle", "📖"), ("book", "📖"), ("watch", "⌚"), ("battery", "🔋"), ("power bank", "🔋"),
        // Clothes
        ("sock", "🧦"), ("shirt", "👕"), ("t-shirt", "👕"), ("tee", "👕"), ("jean", "👖"),
        ("trouser", "👖"), ("pant", "👖"), ("short", "🩳"), ("dress", "👗"), ("skirt", "👗"),
        ("jacket", "🧥"), ("coat", "🧥"), ("hoodie", "🧥"), ("jumper", "🧥"), ("sweater", "🧥"),
        ("underwear", "🩲"), ("boxer", "🩲"), ("bra", "👙"), ("swim", "🩱"), ("bikini", "👙"),
        ("shoe", "👟"), ("trainer", "👟"), ("sneaker", "👟"), ("boot", "🥾"), ("sandal", "🩴"),
        ("flip flop", "🩴"), ("hat", "🧢"), ("cap", "🧢"), ("scarf", "🧣"), ("glove", "🧤"),
        ("sunglass", "🕶️"), ("glasses", "👓"), ("belt", "👔"), ("tie", "👔"), ("pyjama", "🛌"), ("pajama", "🛌"),
        // Toiletries and health
        ("toothbrush", "🪥"), ("toothpaste", "🪥"), ("razor", "🪒"), ("shampoo", "🧴"),
        ("sunscreen", "🧴"), ("suncream", "🧴"), ("lotion", "🧴"), ("deodorant", "🧴"),
        ("soap", "🧼"), ("towel", "🛁"), ("medicine", "💊"), ("pill", "💊"), ("tablets", "💊"),
        ("plaster", "🩹"), ("bandage", "🩹"), ("first aid", "🩹"), ("makeup", "💄"), ("lipstick", "💄"),
        ("brush", "🪮"), ("comb", "🪮"), ("contact", "👁️"),
        // Misc
        ("umbrella", "☂️"), ("water bottle", "🍶"), ("bottle", "🍶"), ("snack", "🍪"),
        ("pillow", "🛏️"), ("mask", "😷"), ("pen", "🖊️"), ("notebook", "📓"), ("map", "🗺️"),
        ("lock", "🔒"), ("souvenir", "🎁"), ("gift", "🎁"), ("toy", "🧸"), ("nappy", "🍼"), ("diaper", "🍼"),
    ]
    // Prepare once, not on every keystroke. Stable sorting preserves the first-listed tie winner.
    .map { (" " + $0.0, $0.1) }
    .sorted { $0.0.count > $1.0.count }

    static func guess(for name: String, fallback: String) -> String {
        // Leading space so we only match at word starts: "socks" hits "sock", "that" misses "hat".
        let lowered = " " + name.lowercased()
        return keywords.first { lowered.contains($0.0) }?.1 ?? fallback
    }
}

// Older trips store the symbol, not whether it was chosen or suggested. Only
// substitute artwork when the symbol still matches the suggestion for this name.
struct PackingIcon: View {
    let name: String
    var emoji: String = ""
    var fallback = EmojiGuess.itemFallback
    var size: CGFloat = 28
    @AppStorage("showIcons") private var showIcons = false

    private static let artwork: [String: ImageResource] = [
        "🎒": .packBackpack, "🧳": .packSuitcase, "🛍️": .packDuffel, "👜": .packTote,
        "🛂": .packPassport, "🔌": .packCharger, "🎧": .packHeadphones, "📷": .packCamera,
        "🧦": .packSocks, "👕": .packShirt, "👟": .packSneakers, "🧥": .packJacket,
        "🍶": .packBottle, "🧴": .packSunscreen, "🪥": .packToothbrush, "📦": .packParcel
    ]

    var body: some View {
        if showIcons {
            let suggested = EmojiGuess.guess(for: name, fallback: fallback)
            let symbol = emoji.isEmpty ? suggested : emoji
            Group {
                if symbol == suggested, let image = Self.artwork[symbol] {
                    Image(image).resizable().scaledToFit()
                } else {
                    Text(symbol).font(.system(size: size * 0.8))
                }
            }
            .frame(width: size, height: size)
            .accessibilityHidden(symbol == suggested)
        }
    }
}

extension Bag {
    @MainActor func icon(size: CGFloat) -> PackingIcon {
        PackingIcon(name: name, emoji: emoji, fallback: EmojiGuess.bagFallback, size: size)
    }
}

extension Item {
    @MainActor func icon(size: CGFloat) -> PackingIcon {
        PackingIcon(name: name, emoji: emoji, size: size)
    }
}

// Keep the editable symbol behind the preview until the user taps it.
struct EmojiField: View {
    @Binding var emoji: String
    let name: String
    let fallback: String
    @FocusState private var editing: Bool

    var body: some View {
        TextField("", text: editing ? $emoji : .constant(""))
            .focused($editing)
            .frame(width: 44, height: 44)
            .multilineTextAlignment(.center)
            .accessibilityValue(emoji)
            .overlay {
                if !editing {
                    PackingIcon(name: name, emoji: emoji.isEmpty ? fallback : emoji, fallback: fallback, size: 34)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            // Keep only the last character typed. Never a word in here.
            .onChange(of: emoji) { _, new in
                let last = String(new.suffix(1))
                if new != last { emoji = last }
            }
            .accessibilityLabel("Emoji")
    }
}
