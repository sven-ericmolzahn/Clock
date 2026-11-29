import Foundation
import Observation
import SwiftUI

@Observable
final class AppState {
    var worldClocks: [WorldClock] {
        didSet { saveWorldClocks() }
    }

    var menuBarFormat: String {
        didSet { defaults.set(menuBarFormat, forKey: "menuBarFormat") }
    }

    var worldClockFormat: String {
        didSet { defaults.set(worldClockFormat, forKey: "worldClockFormat") }
    }

    var worldClocksFirst: Bool {
        didSet { defaults.set(worldClocksFirst, forKey: "worldClocksFirst") }
    }

    var showSeconds: Bool {
        didSet { defaults.set(showSeconds, forKey: "showSeconds") }
    }

    // MARK: - Sprint Settings

    var sprintEnabled: Bool {
        didSet { defaults.set(sprintEnabled, forKey: "sprintEnabled") }
    }

    var sprintCadenceStart: Date {
        didSet { defaults.set(sprintCadenceStart, forKey: "sprintCadenceStart") }
    }

    var sprintCadenceLengthWeeks: Int {
        didSet { defaults.set(sprintCadenceLengthWeeks, forKey: "sprintCadenceLengthWeeks") }
    }

    var sprintAutoRoll: Bool {
        didSet { defaults.set(sprintAutoRoll, forKey: "sprintAutoRoll") }
    }

    var customSprints: [Sprint] {
        didSet { saveCustomSprints() }
    }

    var currentDate: Date = Date()

    let holidayService = HolidayService()
    let updateChecker = UpdateChecker()

    private var timer: Timer?
    private var lastHolidayRefresh: Date = .distantPast
    private let defaults: UserDefaults

    /// The local-only format string for the overlay's large clock display.
    var localDisplayFormat: String {
        menuBarFormat
    }

    var menuBarText: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: Locale.preferredLanguages[0])
        formatter.dateFormat = menuBarFormat.insertingSeconds(showSeconds)
        let localText = formatter.string(from: currentDate)

        let parts = worldClocks.filter(\.showInMenuBar).compactMap { clock -> String? in
            guard let tz = clock.timeZone else { return nil }
            formatter.timeZone = tz
            formatter.dateFormat = worldClockFormat
            return "\(clock.label) \(formatter.string(from: currentDate))"
        }

        if parts.isEmpty {
            return localText
        }

        let worldText = parts.joined(separator: " | ")
        if worldClocksFirst {
            return worldText + " | " + localText
        } else {
            return localText + " | " + worldText
        }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults

        self.menuBarFormat = defaults.string(forKey: "menuBarFormat") ?? "HH:mm"
        self.worldClockFormat = defaults.string(forKey: "worldClockFormat") ?? "HH:mm"
        self.worldClocksFirst = defaults.bool(forKey: "worldClocksFirst")
        self.showSeconds = defaults.bool(forKey: "showSeconds")

        self.sprintEnabled = defaults.bool(forKey: "sprintEnabled")
        self.sprintCadenceStart = (defaults.object(forKey: "sprintCadenceStart") as? Date) ?? Self.mostRecentMonday()
        self.sprintCadenceLengthWeeks = (defaults.object(forKey: "sprintCadenceLengthWeeks") as? Int).flatMap { (1...4).contains($0) ? $0 : nil } ?? 2
        self.sprintAutoRoll = (defaults.object(forKey: "sprintAutoRoll") as? Bool) ?? true

        if let data = defaults.data(forKey: "customSprints"),
           let decoded = try? JSONDecoder().decode([Sprint].self, from: data) {
            self.customSprints = decoded
        } else {
            self.customSprints = []
        }

        if let data = defaults.data(forKey: "worldClocks"),
           let decoded = try? JSONDecoder().decode([WorldClock].self, from: data) {
            self.worldClocks = decoded
        } else {
            self.worldClocks = []
        }

        startTimer()
        refreshHolidays()
    }

    private func startTimer() {
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            guard let self else { return }
            self.currentDate = Date()

            if self.currentDate.timeIntervalSince(self.lastHolidayRefresh) > 60 * 60 {
                self.lastHolidayRefresh = self.currentDate
                self.refreshHolidays()
            }
        }
    }

    private func saveWorldClocks() {
        if let data = try? JSONEncoder().encode(worldClocks) {
            defaults.set(data, forKey: "worldClocks")
        }
    }

    private func saveCustomSprints() {
        if let data = try? JSONEncoder().encode(customSprints) {
            defaults.set(data, forKey: "customSprints")
        }
    }

    func addWorldClock(label: String, timeZoneIdentifier: String, countryCode: String? = nil) {
        let clock = WorldClock(label: label, timeZoneIdentifier: timeZoneIdentifier, countryCode: countryCode)
        worldClocks.append(clock)
        holidayService.fetchIfNeeded(for: clock)
    }

    func removeWorldClocks(at offsets: IndexSet) {
        worldClocks.remove(atOffsets: offsets)
    }

    func moveWorldClocks(from source: IndexSet, to destination: Int) {
        worldClocks.move(fromOffsets: source, toOffset: destination)
    }

    func refreshHolidays() {
        for clock in worldClocks {
            holidayService.fetchIfNeeded(for: clock)
        }
    }

    // MARK: - Sprint Resolution

    /// The sprint containing `date`. Custom sprints win over cadence-derived ones.
    func currentSprint(at date: Date) -> Sprint {
        let calendar = Sprint.mondayCalendar

        if let custom = customSprints.first(where: { $0.contains(date, calendar: calendar) }) {
            return custom
        }

        return cadenceSprint(containing: date, calendar: calendar)
    }

    /// Step forward/backward through the merged sequence of cadence + custom sprints.
    func sprint(offsetFromCurrent offset: Int, reference date: Date) -> Sprint {
        let calendar = Sprint.mondayCalendar
        let sequence = sprintSequence(around: date, calendar: calendar)
        guard !sequence.isEmpty else {
            return cadenceSprint(containing: date, calendar: calendar)
        }
        let current = currentSprint(at: date)
        // Cadence sprints regenerate UUIDs on every call, so locate by date range.
        let currentIndex = sequence.firstIndex(where: {
            $0.id == current.id ||
            ($0.startDate == current.startDate && $0.endDate == current.endDate)
        }) ?? sequence.firstIndex(where: { $0.contains(date, calendar: calendar) })
        ?? 0
        let target = max(0, min(sequence.count - 1, currentIndex + offset))
        return sequence[target]
    }

    /// The merged, ordered list used for navigation: cadence iterations in a wide window
    /// plus any custom sprints in that window, all sorted by start date. Customs and
    /// cadences may overlap — `currentSprint(at:)` decides which one wins for a given date.
    private func sprintSequence(around date: Date, calendar: Calendar) -> [Sprint] {
        let radius = 26
        var cadence: [Sprint] = []
        for offset in -radius...radius {
            cadence.append(cadenceSprint(containing: date, offset: offset, calendar: calendar))
        }

        let windowStart = cadence.first?.startDate ?? date
        let windowEnd = cadence.last?.endDate ?? date
        let customsInWindow = customSprints.filter { sprint in
            // `<` only — see the note in `Sprint.contains(_:calendar:)`.
            !(sprint.endDate < windowStart) && !(windowEnd < sprint.startDate)
        }

        return (cadence + customsInWindow).sorted { $0.startDate < $1.startDate }
    }

    private func cadenceSprint(containing date: Date, calendar: Calendar) -> Sprint {
        guard sprintAutoRoll else {
            return makeCadenceSprint(startingAt: calendar.startOfDay(for: sprintCadenceStart), calendar: calendar)
        }
        return cadenceSprint(containing: date, offset: 0, calendar: calendar)
    }

    /// Cadence sprint at iteration N, where N=0 is the iteration containing `date` (when auto-rolling).
    private func cadenceSprint(containing date: Date, offset: Int, calendar: Calendar) -> Sprint {
        let lengthDays = sprintCadenceLengthWeeks * 7
        let baseStart = calendar.startOfDay(for: sprintCadenceStart)
        let day = calendar.startOfDay(for: date)

        let iterationIndex: Int
        if sprintAutoRoll {
            let daysSinceBase = calendar.dateComponents([.day], from: baseStart, to: day).day ?? 0
            // floor division that handles negatives
            let n = daysSinceBase >= 0
                ? daysSinceBase / lengthDays
                : -(((-daysSinceBase) + lengthDays - 1) / lengthDays)
            iterationIndex = n + offset
        } else {
            iterationIndex = offset
        }

        let start = calendar.date(byAdding: .day, value: iterationIndex * lengthDays, to: baseStart) ?? baseStart
        return makeCadenceSprint(startingAt: start, calendar: calendar)
    }

    private func makeCadenceSprint(startingAt start: Date, calendar: Calendar) -> Sprint {
        let lengthDays = sprintCadenceLengthWeeks * 7
        let end = calendar.date(byAdding: .day, value: lengthDays - 1, to: start) ?? start
        return Sprint(id: UUID(), name: nil, startDate: start, endDate: end, isCustom: false)
    }

    static func mostRecentMonday(from date: Date = Date(), calendar: Calendar = Sprint.mondayCalendar) -> Date {
        let day = calendar.startOfDay(for: date)
        let weekday = calendar.component(.weekday, from: day) // Sunday = 1, Monday = 2, ...
        let daysSinceMonday = (weekday + 5) % 7 // Mon→0, Tue→1, ..., Sun→6
        return calendar.date(byAdding: .day, value: -daysSinceMonday, to: day) ?? day
    }
}

extension String {
    /// Returns the ICU format string with a seconds token appended after the minute
    /// field, reusing whatever separator precedes the minutes (defaults to ":").
    /// Returns the string unchanged when `enabled` is false, seconds are already
    /// present, or there is no minute field to attach them to.
    func insertingSeconds(_ enabled: Bool) -> String {
        guard enabled, !contains("ss"), let range = range(of: "mm") else { return self }

        let separator: String
        if range.lowerBound > startIndex {
            let preceding = self[index(before: range.lowerBound)]
            separator = (preceding == ":" || preceding == ".") ? String(preceding) : ":"
        } else {
            separator = ":"
        }

        return replacingCharacters(in: range, with: "mm" + separator + "ss")
    }
}
