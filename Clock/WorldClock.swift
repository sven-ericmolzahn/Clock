import Foundation

struct WorldClock: Identifiable, Codable, Hashable {
    var id: UUID
    var label: String
    var timeZoneIdentifier: String
    var countryCode: String?
    var showInMenuBar: Bool
    var teamSize: Int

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

    init(id: UUID = UUID(), label: String, timeZoneIdentifier: String, countryCode: String? = nil, showInMenuBar: Bool = false, teamSize: Int = 1) {
        self.id = id
        self.label = label
        self.timeZoneIdentifier = timeZoneIdentifier
        self.countryCode = countryCode
        self.showInMenuBar = showInMenuBar
        self.teamSize = teamSize
    }

    private enum CodingKeys: String, CodingKey {
        case id, label, timeZoneIdentifier, countryCode, showInMenuBar, teamSize
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decode(UUID.self, forKey: .id)
        self.label = try container.decode(String.self, forKey: .label)
        self.timeZoneIdentifier = try container.decode(String.self, forKey: .timeZoneIdentifier)
        self.countryCode = try container.decodeIfPresent(String.self, forKey: .countryCode)
        self.showInMenuBar = try container.decodeIfPresent(Bool.self, forKey: .showInMenuBar) ?? false
        self.teamSize = try container.decodeIfPresent(Int.self, forKey: .teamSize) ?? 1
    }
}
