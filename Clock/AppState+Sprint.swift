import Foundation

/// Who is available during a sprint, in person-days.
struct SprintCapacity {
    struct Absence: Identifiable {
        let day: Date
        let clocks: [WorldClock]
        let people: Int
        var id: Date { day }
    }

    let days: [Date]
    let teamSize: Int
    /// Workdays on which at least one team is off.
    let absences: [Absence]

    var total: Int { days.count * teamSize }
    var lost: Int { absences.reduce(0) { $0 + $1.people } }
    var available: Int { total - lost }

    func present(on day: Date) -> Int {
        teamSize - (absences.first { $0.day == day }?.people ?? 0)
    }
}

extension AppState {
    /// Places with a team, i.e. the ones that count for the sprint.
    var teams: [WorldClock] { worldClocks.filter { $0.teamSize > 0 } }

    // MARK: - Finding sprints

    /// The sprint containing `date`. Custom sprints win; a regular sprint that
    /// overlaps one is cut short, so every day belongs to exactly one sprint.
    func sprint(at date: Date) -> Sprint {
        let calendar = Sprint.mondayCalendar
        if let custom = customSprints.first(where: { $0.contains(date, calendar: calendar) }) {
            return custom
        }

        var sprint = regularSprint(at: date)
        let day = calendar.startOfDay(for: date)
        for custom in customSprints {
            let customStart = calendar.startOfDay(for: custom.startDate)
            let customEnd = calendar.startOfDay(for: custom.endDate)
            if day < customStart, let last = calendar.date(byAdding: .day, value: -1, to: customStart) {
                sprint.endDate = min(sprint.endDate, last)
            } else if customEnd < day, let first = calendar.date(byAdding: .day, value: 1, to: customEnd) {
                sprint.startDate = max(sprint.startDate, first)
            }
        }
        return sprint
    }

    /// The next (`forward`) or previous sprint, skipping leftovers without workdays.
    func sprint(after sprint: Sprint, forward: Bool) -> Sprint {
        let calendar = Sprint.mondayCalendar
        var result = sprint
        for _ in 0..<10 {
            let edge = forward ? result.endDate : result.startDate
            guard let next = calendar.date(byAdding: .day, value: forward ? 1 : -1, to: calendar.startOfDay(for: edge)) else { break }
            result = self.sprint(at: next)
            if !result.workdays().isEmpty { break }
        }
        return result
    }

    /// Counts regular sprints from the configured start, so neighbours can alternate in colour.
    func regularSprintIndex(at date: Date) -> Int {
        let calendar = Sprint.mondayCalendar
        let base = calendar.startOfDay(for: sprintCadenceStart)
        let days = calendar.dateComponents([.day], from: base, to: calendar.startOfDay(for: date)).day ?? 0
        return Int((Double(days) / Double(sprintCadenceLengthWeeks * 7)).rounded(.down))
    }

    /// The sprint of the regular rhythm at `date`, ignoring custom ones.
    func regularSprint(at date: Date) -> Sprint {
        let calendar = Sprint.mondayCalendar
        let length = sprintCadenceLengthWeeks * 7
        let base = calendar.startOfDay(for: sprintCadenceStart)
        let start = calendar.date(byAdding: .day, value: regularSprintIndex(at: date) * length, to: base) ?? base
        let end = calendar.date(byAdding: .day, value: length - 1, to: start) ?? start
        return Sprint(startDate: start, endDate: end, isCustom: false)
    }

    // MARK: - Changing sprints

    /// Custom sprints that a new one with these dates would replace.
    func customSprints(overlapping start: Date, _ end: Date) -> [Sprint] {
        let range = Sprint(startDate: start, endDate: end, isCustom: true)
        return customSprints.filter { $0.overlaps(range, calendar: Sprint.mondayCalendar) }
    }

    @discardableResult
    func addCustomSprint(name: String? = nil, from start: Date, to end: Date) -> Sprint {
        let trimmed = name?.trimmingCharacters(in: .whitespaces)
        let sprint = Sprint(name: trimmed?.isEmpty == false ? trimmed : nil, startDate: start, endDate: end, isCustom: true)
        let replaced = Set(customSprints(overlapping: start, end).map(\.id))
        customSprints = (customSprints.filter { !replaced.contains($0.id) } + [sprint]).sorted { $0.startDate < $1.startDate }
        return sprint
    }

    func updateCustomSprint(_ id: UUID, _ change: (inout Sprint) -> Void) {
        guard let index = customSprints.firstIndex(where: { $0.id == id }) else { return }
        var sprint = customSprints[index]
        change(&sprint)
        if sprint.endDate < sprint.startDate { sprint.endDate = sprint.startDate }
        customSprints[index] = sprint
    }

    func removeCustomSprint(_ id: UUID) {
        customSprints.removeAll { $0.id == id }
    }

    /// Changes how long regular sprints are; the one at `day` keeps its start.
    func setSprintLength(weeks: Int, keepingStartAt day: Date) {
        let start = regularSprint(at: day).startDate
        sprintCadenceLengthWeeks = min(4, max(1, weeks))
        sprintCadenceStart = start
    }

    // MARK: - Days off and capacity

    /// Why the team at `clock` is off on `day`, or nil if it works.
    func dayOffReason(for clock: WorldClock, on day: Date) -> String? {
        switch clock.dayOverrides[DayKey.string(for: day)] {
        case true: holidayService.holiday(for: clock, on: day)?.localName ?? String(localized: "Day off")
        case false: nil
        case nil: holidayService.holiday(for: clock, on: day)?.localName
        }
    }

    /// Switches a team between off and working on `day`.
    func toggleDayOff(for clock: WorldClock, on day: Date) {
        guard let index = worldClocks.firstIndex(where: { $0.id == clock.id }) else { return }
        let key = DayKey.string(for: day)
        let isOff = dayOffReason(for: clock, on: day) != nil
        let isHoliday = holidayService.holiday(for: clock, on: day) != nil
        // Store only what differs from the holiday calendar.
        worldClocks[index].dayOverrides[key] = isOff == isHoliday ? !isOff : nil
    }

    func setTeamSize(_ size: Int, for clock: WorldClock) {
        guard let index = worldClocks.firstIndex(where: { $0.id == clock.id }) else { return }
        worldClocks[index].teamSize = min(99, max(0, size))
    }

    func capacity(of sprint: Sprint) -> SprintCapacity {
        let days = sprint.workdays()
        let teams = teams
        let absences = days.compactMap { day -> SprintCapacity.Absence? in
            let off = teams.filter { dayOffReason(for: $0, on: day) != nil }
            return off.isEmpty ? nil : .init(day: day, clocks: off, people: off.reduce(0) { $0 + $1.teamSize })
        }
        return SprintCapacity(days: days, teamSize: teams.reduce(0) { $0 + $1.teamSize }, absences: absences)
    }

    /// Loads holidays for everything that is visible in the panel.
    func loadHolidays(showing dates: [Date]) {
        for clock in worldClocks {
            holidayService.fetchIfNeeded(for: clock, showing: dates)
        }
    }
}
