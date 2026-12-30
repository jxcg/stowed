import SwiftData
import SwiftUI

// The Trips page as an open book on a folding phone (#117).
// In: a panel and the cards.
// Out: with a fold down the screen, the panel sits left of it and the cards right, nothing under
// the fold itself. With no fold (other iPhones, the outer display, iOS 27.0, a sideways fold)
// it is the cards alone, laid out exactly as before.
struct FoldSpread<Panel: View, Cards: View>: View {
    @ViewBuilder let panel: () -> Panel
    @ViewBuilder let cards: () -> Cards
    @State private var fold: CGRect?

    var body: some View {
        HStack(spacing: 0) {
            if let fold {
                panel()
                    .frame(width: fold.minX)
                    .frame(maxHeight: .infinity, alignment: .top)
                Color.clear.frame(width: fold.width)
            }
            // Always the last child, so the deck keeps its place (and its state) when the
            // panel comes and goes.
            cards()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .onGeometryChange(for: CGRect?.self, of: Self.verticalFold) { fold = $0 }
    }

    // Where the fold is, in this view's own coordinates.
    // In: this view's geometry. Out: the fold's frame, or nil if there is no fold, it runs
    // sideways, or it leaves too little room on the left for a panel.
    // Asked for with .includeInactive so a phone lying flat still splits at its crease.
    private nonisolated static func verticalFold(in proxy: GeometryProxy) -> CGRect? {
        guard #available(iOS 27.1, *) else { return nil }
        let regions = proxy.reservedRegions(kind: .division, options: .includeInactive)
        guard let frame = regions.first?.frame, frame.height > frame.width, frame.minX >= 240 else { return nil }
        return frame
    }
}

// The left page: one trip, described.
// In: the trip on top of the deck. Out: countdown, name, bags with their item counts, the next
// plans, and how much is home once the return check has started.
struct TripSpreadPanel: View {
    let trip: Trip

    private static var maxBags: Int { 6 }
    private static var maxPlans: Int { 4 }

    // Plans from today on, soonest first, then the ones with no day.
    private var nextPlans: [TripPlan] {
        let today = PlanDay().key(for: .now)
        let sections = trip.planSections.filter { $0.day.map { $0 >= today } ?? true }
        return Array(sections.flatMap(\.plans).prefix(Self.maxPlans))
    }

    var body: some View {
        let bags = trip.bags.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        let plans = nextPlans
        VStack(alignment: .leading, spacing: 28) {
            VStack(alignment: .leading, spacing: 6) {
                label(trip.countdown())
                Text(trip.name)
                    .font(.system(.largeTitle, design: .serif, weight: .bold))
                    .lineLimit(2)
                    .minimumScaleFactor(0.6)
                if let start = trip.startDate {
                    Text(start..<max(start, trip.endDate ?? start), format: .interval.day().month())
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }

            if bags.isEmpty, plans.isEmpty {
                Text("Nothing packed or planned yet.").foregroundStyle(.secondary)
            }

            if !bags.isEmpty {
                section("BAGS") {
                    ForEach(bags.prefix(Self.maxBags)) { bag in
                        row(Text(bag.emoji), bag.name, trailing: "\(bag.items.count)")
                    }
                    if bags.count > Self.maxBags {
                        Text("+\(bags.count - Self.maxBags) more").font(.footnote).foregroundStyle(.secondary)
                    }
                }
            }

            if !plans.isEmpty {
                section("NEXT") {
                    ForEach(plans) { plan in
                        let day = plan.day.flatMap { PlanDay().date(for: $0) }
                        row(Text(Image(systemName: plan.planCategory.symbol)), plan.title,
                            trailing: day?.formatted(.dateTime.weekday(.abbreviated).day()) ?? "")
                    }
                }
            }

            if trip.hasStartedReturn {
                let progress = trip.returnProgress
                section("HOME") {
                    ProgressView(value: Double(progress.confirmed), total: Double(max(1, progress.expected))) {
                        Text("\(progress.confirmed) of \(progress.expected) items").font(.subheadline)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 28)
        .padding(.top, 40)
    }

    // Small wide capitals, the same voice as the stat labels on the card.
    private func label(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11, weight: .semibold).width(.expanded))
            .foregroundStyle(.secondary)
    }

    private func section(_ title: String, @ViewBuilder rows: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            label(title)
            rows()
        }
    }

    // mark | name ......... count or day
    private func row(_ mark: Text, _ name: String, trailing: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            mark.frame(width: 24)
            Text(name).lineLimit(1)
            Spacer(minLength: 8)
            Text(trailing).monospacedDigit().foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }
}
