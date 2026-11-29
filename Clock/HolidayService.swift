import Foundation

struct PublicHoliday: Codable, Sendable {
    var date: String
    var localName: String
    var name: String
    var countryCode: String
    /// False for holidays that only apply in some subdivisions (see `counties`).
    /// Optional so older or partial responses still decode; nil counts as nationwide.
    var global: Bool? = nil
    /// ISO 3166-2 subdivision codes (e.g. "GB-SCT") for regional holidays.
    var counties: [String]? = nil

    /// Whether this holiday is a day off in `region` (an ISO 3166-2 code).
    /// Without a region only nationwide holidays count.
    func applies(toRegion region: String?) -> Bool {
        if global != false { return true }
        guard let region, let counties else { return false }
        return counties.contains(region)
    }
}

@Observable
final class HolidayService {
    /// Upcoming holidays per country code, in date order (observed by the views).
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

    /// The next holiday that is a day off at the clock's location.
    func nextHoliday(for clock: WorldClock) -> PublicHoliday? {
        guard let code = resolveCountryCode(for: clock)?.uppercased() else { return nil }
        return cache[code]?.first { $0.applies(toRegion: clock.region) }
    }

    /// Subdivisions (ISO 3166-2 codes) that have regional holidays in the
    /// fetched data for the clock's country, sorted. Empty if there are none.
    func regions(for clock: WorldClock) -> [String] {
        guard let code = resolveCountryCode(for: clock)?.uppercased(), let entries = cache[code] else { return [] }
        return Array(Set(entries.flatMap { $0.counties ?? [] })).sorted()
    }

    /// Replaces the cached holidays for a country (used after fetching, and by tests).
    func store(_ holidays: [PublicHoliday], forCountry code: String) {
        cache[code.uppercased()] = holidays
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
            guard holiday.applies(toRegion: clock.region) else { return nil }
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
            store(holidays, forCountry: countryCode)
            fetchedAt[countryCode] = Date()
        } catch {
            // Silently fail — holidays are optional info
        }
        inFlight.remove(countryCode)
    }
}
