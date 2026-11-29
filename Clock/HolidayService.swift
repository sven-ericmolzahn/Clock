import Foundation

struct PublicHoliday: Codable, Sendable {
    var date: String
    var localName: String
    var name: String
    var countryCode: String
}

@Observable
final class HolidayService {
    var nextHolidays: [String: PublicHoliday] = [:]

    private var cache: [String: [PublicHoliday]] = [:]
    private var fetchedAt: [String: Date] = [:]
    private var inFlight: Set<String> = []
    private static let staleInterval: TimeInterval = 24 * 60 * 60

    private static let timeZoneToCountry: [String: String] = {
        guard let contents = try? String(contentsOfFile: "/usr/share/zoneinfo/zone.tab", encoding: .utf8) else {
            return [:]
        }
        var mapping: [String: String] = [:]
        for line in contents.components(separatedBy: "\n") {
            guard !line.hasPrefix("#"), !line.isEmpty else { continue }
            let fields = line.components(separatedBy: "\t")
            guard fields.count >= 3 else { continue }
            mapping[fields[2]] = fields[0]
        }
        return mapping
    }()

    static func countryCode(for timeZoneIdentifier: String) -> String? {
        timeZoneToCountry[timeZoneIdentifier]
    }

    func resolveCountryCode(for clock: WorldClock) -> String? {
        if let code = clock.countryCode { return code }
        return Self.countryCode(for: clock.timeZoneIdentifier)
    }

    func nextHoliday(for clock: WorldClock) -> PublicHoliday? {
        guard let code = resolveCountryCode(for: clock)?.uppercased() else { return nil }
        return nextHolidays[code]
    }

    private static let dateParser: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        return f
    }()

    /// Holidays for `clock`'s country whose date falls in `range` (inclusive).
    /// Returns dates as start-of-day in the local calendar so they compare against
    /// other start-of-day dates from `Sprint.workdays`.
    func holidays(for clock: WorldClock, in range: ClosedRange<Date>) -> [(date: Date, name: String)] {
        guard let code = resolveCountryCode(for: clock)?.uppercased(),
              let entries = cache[code] else { return [] }

        let calendar = Calendar.current
        let lower = calendar.startOfDay(for: range.lowerBound)
        let upper = calendar.startOfDay(for: range.upperBound)

        return entries.compactMap { holiday -> (date: Date, name: String)? in
            guard let parsed = Self.dateParser.date(from: holiday.date) else { return nil }
            let components = Self.dateParser.calendar.dateComponents([.year, .month, .day], from: parsed)
            guard let localDate = calendar.date(from: components) else { return nil }
            let day = calendar.startOfDay(for: localDate)
            // `<` only — see the note in `Sprint.contains(_:calendar:)`.
            guard !(day < lower), !(upper < day) else { return nil }
            return (day, holiday.localName)
        }
    }

    func fetchIfNeeded(for clock: WorldClock) {
        guard let code = resolveCountryCode(for: clock)?.uppercased(), !code.isEmpty else { return }
        guard !inFlight.contains(code) else { return }

        let lastFetch = fetchedAt[code] ?? .distantPast
        guard Date().timeIntervalSince(lastFetch) > Self.staleInterval else { return }

        inFlight.insert(code)

        Task {
            await fetch(countryCode: code)
        }
    }

    private func fetch(countryCode: String) async {
        guard let url = URL(string: "https://date.nager.at/api/v3/NextPublicHolidays/\(countryCode)") else {
            inFlight.remove(countryCode)
            return
        }

        do {
            let (data, response) = try await URLSession.shared.data(from: url)

            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                inFlight.remove(countryCode)
                return
            }

            let decoder = JSONDecoder()
            let holidays = try decoder.decode([PublicHoliday].self, from: data)
            cache[countryCode] = holidays
            fetchedAt[countryCode] = Date()
            if let first = holidays.first {
                nextHolidays[countryCode] = first
            }
        } catch {
            // Silently fail — holidays are optional info
        }
        inFlight.remove(countryCode)
    }
}
