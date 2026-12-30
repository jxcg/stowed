import SwiftUI

enum DividerShape: String, CaseIterable {
    case ticket, sweep
    var title: String { rawValue.capitalized }
}

struct TripCard: View {
    let trip: Trip
    @AppStorage("dividerShape") private var dividerShape = DividerShape.ticket
    private let ink = Color(red: 0.055, green: 0.09, blue: 0.16)

    var body: some View {
        let finish = trip.cardPalette.metalFinish
        VStack(spacing: 0) {
            TravelPrint(seed: trip.textureSeed, finish: finish, ink: ink)
                .overlay(alignment: .bottom) {
                    TripCardChips(trip: trip, background: .white, border: finish.sun)
                }
                .accessibilityHidden(true)
            Canvas { context, size in
                var line = Path()
                line.move(to: .zero)
                let end = CGPoint(x: size.width, y: 0)
                if dividerShape == .ticket {
                    line.addLine(to: end)
                    context.stroke(line, with: .color(ink), style: StrokeStyle(lineWidth: 3, dash: [5, 4]))
                } else {
                    line.addQuadCurve(to: end, control: CGPoint(x: size.width / 2, y: 16))
                    context.fill(line, with: .color(ink))
                }
            }
            .frame(height: 8)
            TripCardDetails(trip: trip, text: ink)
            Text(trip.startDate?.formatted(.dateTime.day().month(.abbreviated).year()).uppercased() ?? "NO DATES")
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .tracking(1.5)
                .foregroundStyle(ink)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, 16)
                .padding(.trailing, 120)
                .frame(height: 64)
        }
        .background(LinearGradient(colors: [Color(white: 0.8), .white, Color(white: 0.8), Color(white: 0.95)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing))
        .clipShape(RoundedRectangle(cornerRadius: 22))
        .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(ink.opacity(0.16)))
        .aspectRatio(0.72, contentMode: .fit)
        .accessibilityElement(children: .combine)
    }
}

// One static print per trip. The sun, ridge line and luggage stamp share the trip's stable seed.
private struct TravelPrint: View {
    let seed: UInt64
    let finish: MetalFinish
    let ink: Color
    private static let marks = ["mappin.and.ellipse", "airplane", "globe.europe.africa.fill", "suitcase.fill",
                                "map.fill", "mountain.2.fill", "building.2.fill", "ferry.fill"]

    var body: some View {
        Canvas { context, size in
            let w = size.width, h = size.height
            let sunX = w * (0.49 + CGFloat(seed % 23) / 100)
            let r = min(w * 0.31, h * 0.4)
            let sun = CGRect(x: sunX - r, y: h * 0.46 - r, width: 2 * r, height: 2 * r)
            context.fill(Path(ellipseIn: sun), with: .color(finish.sun))

            // Graduation in the size of the dots gives the ridge a screen-printed edge.
            let crest = w * (0.18 + CGFloat((seed >> 5) % 36) / 100)
            var ridge = Path()
            ridge.move(to: CGPoint(x: 0, y: h))
            var dots = Path()
            for column in 0...64 {
                let x = CGFloat(column) * w / 64
                let y = h * (0.6 + 0.16 * sin((x - crest) * 5 / max(w, 1)))
                ridge.addLine(to: CGPoint(x: x, y: y))
                for row in 1...9 {
                    let d = w / 64 * (1 - CGFloat(row) / 10)
                    dots.addEllipse(in: CGRect(x: x - d / 2, y: y - CGFloat(row) * w / 64, width: d, height: d))
                }
            }
            ridge.addLine(to: CGPoint(x: w, y: h))
            context.fill(ridge, with: .color(finish.ridge))
            context.fill(dots, with: .color(finish.ridge))
            var coast = Path()
            coast.move(to: CGPoint(x: 0, y: h * 0.84))
            coast.addCurve(to: CGPoint(x: w, y: h * 0.48), control1: CGPoint(x: w * 0.48, y: h),
                           control2: CGPoint(x: w * 0.68, y: h * 0.46))
            coast.addLine(to: CGPoint(x: w, y: h))
            coast.addLine(to: CGPoint(x: 0, y: h))
            context.fill(coast, with: .color(ink))

            let unit = min(w / 4, h / 3)
            context.translateBy(x: w * 0.27, y: h * 0.53)
            context.rotate(by: .degrees(-14))
            context.scaleBy(x: unit, y: unit)
            var tag = Path()
            tag.addLines([CGPoint(x: -0.5, y: 0.72), CGPoint(x: -0.5, y: -0.42),
                          CGPoint(x: -0.2, y: -0.72), CGPoint(x: 0.2, y: -0.72),
                          CGPoint(x: 0.5, y: -0.42), CGPoint(x: 0.5, y: 0.72)])
            tag.closeSubpath()
            tag.addEllipse(in: CGRect(x: -0.075, y: -0.56, width: 0.15, height: 0.15))
            context.fill(tag, with: .color(Color(red: 1, green: 0.97, blue: 0.88)), style: FillStyle(eoFill: true))
            context.stroke(tag, with: .color(ink), lineWidth: 0.018)
            let mark = Self.marks[Int(seed % UInt64(Self.marks.count))]
            var symbol = context.resolve(Image(systemName: mark))
            symbol.shading = .color(ink)
            context.draw(symbol, in: CGRect(x: -0.31, y: -0.18, width: 0.62, height: 0.62))
        }
        .clipped()
    }
}
