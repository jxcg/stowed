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
            Picker("Year", selection: $year) {
                Text("All years").tag(nil as Int?)
                ForEach(years, id: \.self) { value in
                    Text(String(value)).tag(value as Int?)
                }
            }
            .pickerStyle(.menu)

            Section(matches.count == 1 ? "1 trip" : "\(matches.count) trips") {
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
                                .frame(width: 64, height: 64)
                                .clipShape(.rect(cornerRadius: 10))
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(trip.name).font(.headline)
                                Text(trip.archiveDates)
                                Text(trip.archiveNights + (trip.savedAt == nil ? "" : " · Saved"))
                            }
                            .font(.subheadline)
                            .accessibilityElement(children: .combine)
                        }
                    }
                    .swipeActions {
                        Button("Delete", systemImage: "trash", role: .destructive) { onDelete(trip) }
                    }
                }
            }
        }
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

    var archiveNights: String {
        guard let startDate, let endDate else { return "Nights unknown" }
        let calendar = Calendar.current
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: startDate),
                                           to: calendar.startOfDay(for: endDate)).day ?? 0
        return days <= 0 ? "Day trip" : days == 1 ? "1 night" : "\(days) nights"
    }
}

struct TripPrint: View {
    let name: String

    var body: some View {
        Image(Trip.artwork(for: name))
            .resizable().scaledToFit()
            .clipShape(.rect(cornerRadius: 12))
            .accessibilityHidden(true)
    }
}
