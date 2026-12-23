import Foundation

struct Sprint: Identifiable, Codable, Hashable {
    var id: UUID
    var name: String?
    var startDate: Date
    var endDate: Date
    var isCustom: Bool

    init(id: UUID = UUID(), name: String? = nil, startDate: Date, endDate: Date, isCustom: Bool) {
        self.id = id
        self.name = name
        self.startDate = startDate
        self.endDate = endDate
        self.isCustom = isCustom
    }

    func contains(_ date: Date, calendar: Calendar = .current) -> Bool {
        let day = calendar.startOfDay(for: date)
        // Date comparisons use only `<`: the Xcode 27 SDK weak-links `Date.<=`/`>=`
        // as new Foundation symbols, and some macOS builds don't export them, so
        // calling them jumps to a null address.
        return !(day < calendar.startOfDay(for: startDate)) && !(calendar.startOfDay(for: endDate) < day)
    }

    func overlaps(_ other: Sprint, calendar: Calendar = .current) -> Bool {
        let aStart = calendar.startOfDay(for: startDate)
        let aEnd = calendar.startOfDay(for: endDate)
        let bStart = calendar.startOfDay(for: other.startDate)
        let bEnd = calendar.startOfDay(for: other.endDate)
        return !(bEnd < aStart) && !(aEnd < bStart)
    }

    /// The dates people plan with: a regular sprint runs through Sunday, but is
    /// shown up to its last workday. Custom sprints show the dates the user chose.
    var dateRangeText: String {
        let days = isCustom ? [] : workdays()
        return Self.dateRangeText(start: days.first ?? startDate, end: days.last ?? endDate)
    }

    /// Same dates and kind. Regular sprints get a new `id` on every lookup.
    func isSame(as other: Sprint) -> Bool {
        isCustom == other.isCustom && startDate == other.startDate && endDate == other.endDate
    }

    static func dateRangeText(start: Date, end: Date) -> String {
        // Localized range, e.g. "Nov 23 – Dec 6" in English, "23. Nov. – 6. Dez." in German.
        let formatter = DateIntervalFormatter()
        formatter.locale = Locale(identifier: Locale.preferredLanguages[0])
        formatter.dateTemplate = "MMMd"
        return formatter.string(from: start, to: end)
    }

    /// Mon-Fri days in [startDate, endDate], at start-of-day in `calendar`.
    func workdays(calendar: Calendar = mondayCalendar) -> [Date] {
        var days: [Date] = []
        var cursor = calendar.startOfDay(for: startDate)
        let last = calendar.startOfDay(for: endDate)
        while !(last < cursor) {
            let weekday = calendar.component(.weekday, from: cursor)
            // Sunday = 1, Saturday = 7 in Gregorian (independent of firstWeekday)
            if weekday != 1 && weekday != 7 {
                days.append(cursor)
            }
            guard let next = calendar.date(byAdding: .day, value: 1, to: cursor) else { break }
            cursor = next
        }
        return days
    }

    static var mondayCalendar: Calendar {
        var cal = Calendar.current
        cal.firstWeekday = 2
        return cal
    }
}
