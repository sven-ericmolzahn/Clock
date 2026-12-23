import Foundation

struct WorldClock: Identifiable, Codable, Hashable {
    var id: UUID
    var label: String
    var timeZoneIdentifier: String
    var countryCode: String?
    var showInMenuBar: Bool
    var teamSize: Int
    /// Optional ISO 3166-2 subdivision (e.g. "GB-ENG") so regional public
    /// holidays are counted; nil means only nationwide holidays.
    var region: String?
    /// Days the user changed by hand, keyed by `DayKey`: true = the team is off
    /// (e.g. a bridge day), false = it works despite a public holiday.
    var dayOverrides: [String: Bool]

    var timeZone: TimeZone? {
        TimeZone(identifier: timeZoneIdentifier)
    }

    var resolvedCountryCode: String? {
        countryCode ?? HolidayService.countryCode(for: timeZoneIdentifier)
    }

    var flagEmoji: String? {
        guard let code = resolvedCountryCode?.uppercased(), code.count == 2 else { return nil }
        let scalars = code.unicodeScalars.compactMap { Unicode.Scalar(0x1F1E6 + $0.value - 0x41) }
        guard scalars.count == 2 else { return nil }
        return String(scalars.map { Character($0) })
    }

    init(id: UUID = UUID(), label: String, timeZoneIdentifier: String, countryCode: String? = nil, showInMenuBar: Bool = false, teamSize: Int = 1, region: String? = nil, dayOverrides: [String: Bool] = [:]) {
        self.id = id
        self.label = label
        self.timeZoneIdentifier = timeZoneIdentifier
        self.countryCode = countryCode
        self.showInMenuBar = showInMenuBar
        self.teamSize = teamSize
        self.region = region
        self.dayOverrides = dayOverrides
    }

    private enum CodingKeys: String, CodingKey {
        case id, label, timeZoneIdentifier, countryCode, showInMenuBar, teamSize, region, dayOverrides
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decode(UUID.self, forKey: .id)
        self.label = try container.decode(String.self, forKey: .label)
        self.timeZoneIdentifier = try container.decode(String.self, forKey: .timeZoneIdentifier)
        self.countryCode = try container.decodeIfPresent(String.self, forKey: .countryCode)
        self.showInMenuBar = try container.decodeIfPresent(Bool.self, forKey: .showInMenuBar) ?? false
        self.teamSize = try container.decodeIfPresent(Int.self, forKey: .teamSize) ?? 1
        self.region = try container.decodeIfPresent(String.self, forKey: .region)
        self.dayOverrides = try container.decodeIfPresent([String: Bool].self, forKey: .dayOverrides) ?? [:]
    }
}
