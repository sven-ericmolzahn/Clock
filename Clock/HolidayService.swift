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

/// Calendar days as "yyyy-MM-dd", the format of the holiday API. Comparing and
/// looking up days as strings avoids time zone and daylight saving surprises.
enum DayKey {
    static func string(for date: Date) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    static func year(of date: Date) -> Int {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        return calendar.component(.year, from: date)
    }
}

/// Public holidays per country, loaded one calendar year at a time. Whole years
/// matter: a sprint's capacity must not change once one of its holidays is over.
@Observable
final class HolidayService {
    /// country code → year → holidays in date order (observed by the views)
    private var cache: [String: [Int: [PublicHoliday]]] = [:]
    /// country code → `DayKey` → holidays
    private var byDay: [String: [String: [PublicHoliday]]] = [:]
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

    /// The next holiday (today included) that is a day off at the clock's location.
    func nextHoliday(for clock: WorldClock, on date: Date = Date()) -> PublicHoliday? {
        let today = DayKey.string(for: date)
        return entries(for: clock).first { !($0.date < today) && $0.applies(toRegion: clock.region) }
    }

    /// The holiday that makes `date` a day off at the clock's location, if any.
    func holiday(for clock: WorldClock, on date: Date) -> PublicHoliday? {
        guard let code = resolveCountryCode(for: clock)?.uppercased() else { return nil }
        return byDay[code]?[DayKey.string(for: date)]?.first { $0.applies(toRegion: clock.region) }
    }

    /// Subdivisions (ISO 3166-2 codes) that have regional holidays in the
    /// fetched data for the clock's country, sorted. Empty if there are none.
    func regions(for clock: WorldClock) -> [String] {
        Array(Set(entries(for: clock).flatMap { $0.counties ?? [] })).sorted()
    }

    private func entries(for clock: WorldClock) -> [PublicHoliday] {
        guard let code = resolveCountryCode(for: clock)?.uppercased(), let years = cache[code] else { return [] }
        return years.keys.sorted().flatMap { years[$0] ?? [] }
    }

    /// Replaces the cached holidays of every year in `holidays` (used after
    /// fetching, and by tests).
    func store(_ holidays: [PublicHoliday], forCountry code: String) {
        let code = code.uppercased()
        for (year, entries) in Dictionary(grouping: holidays, by: { Int($0.date.prefix(4)) ?? 0 }) {
            cache[code, default: [:]][year] = entries.sorted { $0.date < $1.date }
        }
        byDay[code] = Dictionary(grouping: (cache[code] ?? [:]).values.flatMap { $0 }, by: \.date)
    }

    /// Loads this year and the next one, plus the years `dates` fall in.
    func fetchIfNeeded(for clock: WorldClock, showing dates: [Date] = []) {
        guard let code = resolveCountryCode(for: clock)?.uppercased(), !code.isEmpty else { return }
        let thisYear = DayKey.year(of: Date())
        for year in Set([thisYear, thisYear + 1] + dates.map { DayKey.year(of: $0) }) {
            let request = "\(code)/\(year)"
            guard !inFlight.contains(request),
                  Date().timeIntervalSince(fetchedAt[request] ?? .distantPast) > Self.staleInterval else { continue }
            inFlight.insert(request)
            Task {
                await fetch(countryCode: code, year: year)
                inFlight.remove(request)
            }
        }
    }

    private func fetch(countryCode: String, year: Int) async {
        guard let url = URL(string: "https://date.nager.at/api/v3/PublicHolidays/\(year)/\(countryCode)") else { return }
        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else { return }
            store(try JSONDecoder().decode([PublicHoliday].self, from: data), forCountry: countryCode)
            fetchedAt["\(countryCode)/\(year)"] = Date()
        } catch {
            // Silently fail — holidays are optional info; retried with the hourly refresh.
        }
    }
}
