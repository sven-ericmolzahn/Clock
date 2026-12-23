import Foundation
import Observation

/// The three zoom levels of the panel. Month is the calendar; sprint and day are
/// the timeline, in days and in hours.
enum PanelMode: String, CaseIterable {
    case month, sprint, day
}

/// What the panel is looking at. Switching the mode keeps the selected day, so
/// month, sprint and day always show the same place in time.
@Observable
final class PanelModel {
    private(set) var selectedDay: Date
    /// First day of the month shown in the calendar.
    private(set) var displayedMonth: Date

    /// Time shown in the day view, in minutes since local midnight; nil = now.
    var minute: Int?
    /// Text in the time field of the day view.
    var timeInput = "" {
        didSet {
            guard timeInput != oldValue, !timeInput.isEmpty else { return }
            minute = MenuBarPanel.parseTime(timeInput.trimmingCharacters(in: .whitespaces), relativeTo: selectedDay).map { Self.minuteOfDay($0) }
        }
    }

    var isEditingSprint = false
    /// Days marked in the calendar for a new custom sprint, waiting for a name.
    var draft: ClosedRange<Date>?

    private var calendar: Calendar { Sprint.mondayCalendar }

    init(today: Date) {
        selectedDay = today
        displayedMonth = Self.month(of: today)
    }

    func select(_ day: Date) {
        selectedDay = calendar.startOfDay(for: day)
        draft = nil
    }

    /// Shows `day` in the calendar, too.
    func reveal(_ day: Date) {
        select(day)
        displayedMonth = Self.month(of: day)
    }

    func goToToday(_ today: Date) {
        reveal(today)
        minute = nil
        timeInput = ""
    }

    /// One month, sprint or day forward or back.
    func step(forward: Bool, mode: PanelMode, state: AppState) {
        switch mode {
        case .month:
            displayedMonth = calendar.date(byAdding: .month, value: forward ? 1 : -1, to: displayedMonth) ?? displayedMonth
        case .sprint:
            let next = state.sprint(after: state.sprint(at: selectedDay), forward: forward)
            reveal(next.workdays().first ?? next.startDate)
        case .day:
            reveal(calendar.date(byAdding: .day, value: forward ? 1 : -1, to: selectedDay) ?? selectedDay)
        }
    }

    /// The six weeks around `displayedMonth`, Monday to Sunday.
    var weeks: [[Date]] {
        let weekday = calendar.component(.weekday, from: displayedMonth)
        let offset = (weekday + 5) % 7 // Mon→0, …, Sun→6
        return (0..<6).map { week in
            (0..<7).compactMap { calendar.date(byAdding: .day, value: week * 7 + $0 - offset, to: displayedMonth) }
        }
    }

    /// The moment the day view shows: the chosen time, or the current time of day.
    func moment(now: Date) -> Date {
        if minute == nil, calendar.isDate(now, inSameDayAs: selectedDay) { return now }
        let minute = minute ?? Self.minuteOfDay(now)
        return calendar.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: selectedDay) ?? selectedDay
    }

    static func minuteOfDay(_ date: Date) -> Int {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
        return (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
    }

    private static func month(of day: Date) -> Date {
        let calendar = Sprint.mondayCalendar
        return calendar.date(from: calendar.dateComponents([.year, .month], from: day)) ?? day
    }
}
