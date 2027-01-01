import SwiftData
import SwiftUI

// Beside the cards on a wide screen, such as an open iPhone Duo: one trip, described (#117).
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
                        .foregroundStyle(.quiet)
                }
            }

            if bags.isEmpty, plans.isEmpty {
                Text("Nothing packed or planned yet.").foregroundStyle(.quiet)
            }

            if !bags.isEmpty {
                section("BAGS") {
                    ForEach(bags.prefix(Self.maxBags)) { bag in
                        row(bag.icon(size: 24), bag.name, trailing: "\(bag.items.count)")
                    }
                    if bags.count > Self.maxBags {
                        Text("+\(bags.count - Self.maxBags) more").font(.footnote).foregroundStyle(.quiet)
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
                    .tint(.spark)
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
            .foregroundStyle(.quiet)
    }

    private func section(_ title: String, @ViewBuilder rows: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            label(title)
            rows()
        }
    }

    // mark | name ......... count or day
    private func row(_ mark: some View, _ name: String, trailing: String) -> some View {
        HStack(spacing: 10) {
            mark.frame(width: 24)
            Text(name).lineLimit(1)
            Spacer(minLength: 8)
            Text(trailing).monospacedDigit().foregroundStyle(.quiet)
        }
        .accessibilityElement(children: .combine)
    }
}
