import SwiftUI

struct TripArchive: View {
    let trips: [Trip]
    let onDelete: (Trip) -> Void

    @State private var query = ""
    @State private var year: Int?

    var body: some View {
        let years = Set(trips.map(\.archiveYear)).sorted(by: >)
        let search = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let matches = trips.filter { trip in
            guard year == nil || trip.archiveYear == year else { return false }
            return search.isEmpty || trip.name.localizedStandardContains(search)
                || trip.archiveDates.localizedStandardContains(search)
                || trip.archiveStart.formatted(date: .long, time: .omitted).localizedStandardContains(search)
        }

        List {
            Section {
                if matches.isEmpty {
                    Text("No matching trips.")
                    Button("Clear filters") {
                        query = ""
                        year = nil
                    }
                }
                ForEach(matches) { trip in
                    NavigationLink(value: trip) {
                        HStack(spacing: 12) {
                            Image(trip.artworkName)
                                .resizable()
                                .scaledToFill()
                                .frame(width: 78, height: 54)
                                .clipShape(.rect(cornerRadius: 6))
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(trip.name).font(.headline.width(.expanded))
                                Text(trip.archiveDates).foregroundStyle(.secondary)
                                if let summary = trip.tripSummary {
                                    Text(summary).foregroundStyle(.secondary)
                                }
                            }
                            .font(.subheadline)
                            .accessibilityElement(children: .combine)
                        }
                    }
                    .swipeActions {
                        Button("Delete", systemImage: "trash", role: .destructive) { onDelete(trip) }
                    }
                }
            } header: {
                HStack {
                    Text("^[\(matches.count) trips](inflect: true)")
                    Spacer()
                    Picker("Year", selection: $year) {
                        Text("All years").tag(nil as Int?)
                        ForEach(years, id: \.self) { value in
                            Text(String(value)).tag(value as Int?)
                        }
                    }
                    .pickerStyle(.menu).labelsHidden()
                }
            }
            .listRowBackground(Color.clear)
        }
        .scrollContentBackground(.hidden)
        .background(Color.journeyPaper)
        .navigationTitle("All trips")
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Place or date")
    }
}

extension Trip {
    static func artwork(for name: String) -> String {
        let places = ["Sydney", "Tokyo", "Tuscany", "Skagen", "Kyoto", "Giza", "Lagos", "Hakone"]
        return places.first { name.localizedStandardContains($0) } ?? "Lake District"
    }

    var artworkName: String { Self.artwork(for: name) }

    static func featured(in trips: [Trip], today: Date = .now) -> Trip? {
        let midnight = Calendar.current.startOfDay(for: today)
        let open = trips.filter { $0.savedAt == nil }
        let upcoming = open.filter { ($0.endDate ?? $0.startDate ?? .distantPast) >= midnight }
        return upcoming.min { $0.archiveStart < $1.archiveStart }
            ?? open.first { $0.startDate == nil }
            ?? trips.filter { $0.savedAt != nil }.max { ($0.savedAt ?? .distantPast) < ($1.savedAt ?? .distantPast) }
            ?? open.max { $0.archiveStart < $1.archiveStart }
    }

    var archiveStart: Date { startDate ?? createdAt }
    var archiveYear: Int { Calendar.current.component(.year, from: archiveStart) }

    var archiveDates: String {
        guard let startDate, let endDate, endDate > startDate else {
            return archiveStart.formatted(date: .abbreviated, time: .omitted)
        }
        return Date.IntervalFormatStyle().day().month().year().format(startDate..<endDate)
    }

    var tripSummary: String? {
        let status = savedAt == nil ? nil : "Back home"
        guard let startDate, let endDate else { return status }
        let calendar = Calendar.current
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: startDate),
                                           to: calendar.startOfDay(for: endDate)).day ?? 0
        let duration = days <= 0 ? "Day trip" : days == 1 ? "1 night" : "\(days) nights"
        return status.map { duration + " · " + $0 } ?? duration
    }
}

extension Color {
    static let journeyPaper = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark ? .systemBackground : UIColor(red: 0.985, green: 0.98, blue: 0.965, alpha: 1)
    })
    static let journeyInk = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark ? UIColor(red: 0.51, green: 0.84, blue: 0.75, alpha: 1)
            : UIColor(red: 0.06, green: 0.31, blue: 0.28, alpha: 1)
    })
}

struct JourneyButton: View {
    let title: LocalizedStringKey
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title).font(.headline).foregroundStyle(Color(uiColor: .systemBackground))
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent).controlSize(.large)
        .listRowBackground(Color.clear).listRowSeparator(.hidden)
        .listRowInsets(EdgeInsets())
    }
}

struct TripPrint: View {
    let name: String
    var caption: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Image(Trip.artwork(for: name))
                .resizable().scaledToFit().accessibilityHidden(true)
            if let caption {
                Text(caption).font(.footnote).foregroundStyle(.black.opacity(0.8))
                    .padding(.horizontal, 3).padding(.bottom, 3)
            }
        }
        .padding(8)
        .background(.white.shadow(.drop(color: .black.opacity(0.15), radius: 5, y: 3)))
        .rotationEffect(.degrees(-2))
        .frame(maxWidth: 500)
        .padding(.horizontal, 6).padding(.vertical, 14)
    }
}
