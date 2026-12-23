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

    var customSprints: [Sprint] {
        didSet { saveCustomSprints() }
    }

    /// The panel offers sprint planning once; after that it's in the settings.
    var sprintHintDismissed: Bool {
        didSet { defaults.set(sprintHintDismissed, forKey: "sprintHintDismissed") }
    }

    /// The view the panel opens with.
    var panelMode: PanelMode {
        didSet { defaults.set(panelMode.rawValue, forKey: "panelMode") }
    }

    var currentDate: Date = Date()

    /// Start of the current day. Changes once a day, so views that only depend on
    /// the date aren't redrawn every second.
    private(set) var today: Date = Calendar.current.startOfDay(for: Date())

    let holidayService = HolidayService()
    let updater = AppUpdater()

    private var timer: Timer?
    private var lastHolidayRefresh: Date = .distantPast
    private let defaults: UserDefaults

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
        self.sprintHintDismissed = defaults.bool(forKey: "sprintHintDismissed")
        self.panelMode = defaults.string(forKey: "panelMode").flatMap(PanelMode.init(rawValue:)) ?? .month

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
        let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            guard let self else { return }
            self.currentDate = Date()
            let day = Calendar.current.startOfDay(for: self.currentDate)
            if day != self.today { self.today = day }

            if self.currentDate.timeIntervalSince(self.lastHolidayRefresh) > 60 * 60 {
                self.lastHolidayRefresh = self.currentDate
                self.refreshHolidays()
            }
        }
        // Common modes: keep ticking while a dialog or menu is open.
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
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

    /// A binding that finds the clock by id. `ForEach($worldClocks)` binds by
    /// position instead and crashes when a row outlives its clock, which happens
    /// while the row of a deleted clock animates away.
    func binding(for clock: WorldClock) -> Binding<WorldClock> {
        Binding(
            get: { self.worldClocks.first { $0.id == clock.id } ?? clock },
            set: { newValue in
                guard let index = self.worldClocks.firstIndex(where: { $0.id == clock.id }) else { return }
                self.worldClocks[index] = newValue
            }
        )
    }

    func removeWorldClock(_ id: UUID) {
        worldClocks.removeAll { $0.id == id }
    }

    func moveWorldClocks(from source: IndexSet, to destination: Int) {
        worldClocks.move(fromOffsets: source, toOffset: destination)
    }

    func refreshHolidays() {
        for clock in worldClocks {
            holidayService.fetchIfNeeded(for: clock)
        }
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
