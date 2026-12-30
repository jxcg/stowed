import SwiftUI

// A saved palette selects the bag accent and the card's print inks.
enum CardPalette: String, CaseIterable {
    case oxblood, navy, forest, plum, slate, rust, teal, charcoal, ochre, bordeaux

    var neonAccent: Double {
        switch self {
        case .teal, .slate, .navy: 0.52        // cyan
        case .forest, .charcoal, .plum: 0.76   // violet
        case .bordeaux, .oxblood, .rust, .ochre: 0.89  // magenta
        }
    }

}

enum MetalFinish {
    case silver, titanium, champagne

    var sun: Color {
        switch self {
        case .silver: Color(red: 1, green: 0.39, blue: 0.18)
        case .titanium: Color(red: 0.68, green: 0.61, blue: 1)
        case .champagne: Color(red: 1, green: 0.67, blue: 0.2)
        }
    }
    var ridge: Color {
        switch self {
        case .silver: Color(red: 0.04, green: 0.49, blue: 0.45)
        case .titanium: Color(red: 0.12, green: 0.26, blue: 0.83)
        case .champagne: Color(red: 0.81, green: 0.18, blue: 0.24)
        }
    }

}

extension CardPalette {
    // Which finish a trip gets. Ten palettes onto three finishes, so it is random in practice
    // but fixed to the trip.
    var metalFinish: MetalFinish {
        switch self {
        case .oxblood, .bordeaux, .rust: .champagne
        case .navy, .slate, .charcoal: .titanium
        default: .silver
        }
    }
}
