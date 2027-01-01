import SwiftUI

struct NeonInk {
    let accent: Double
    let dark: Bool

    // Pale blue into lavender by day, deep indigo by night.
    var ground: LinearGradient {
        let stops: [Color] = dark
            ? [Color(hue: 0.70, saturation: 0.55, brightness: 0.36), Color(hue: 0.73, saturation: 0.7, brightness: 0.16)]
            : [Color(hue: 0.58, saturation: 0.1, brightness: 0.99), Color(hue: 0.73, saturation: 0.14, brightness: 0.92)]
        return LinearGradient(colors: stops, startPoint: .top, endPoint: .bottom)
    }

    // The trip's accent, running from light to dark across the frame.
    var rim: LinearGradient {
        LinearGradient(colors: [Color(hue: accent, saturation: dark ? 0.42 : 0.5, brightness: dark ? 0.82 : 0.9),
                                Color(hue: accent - 0.09, saturation: dark ? 0.8 : 0.7, brightness: dark ? 0.46 : 0.68)],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}
