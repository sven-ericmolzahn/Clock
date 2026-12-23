import SwiftUI

/// The calendar: sprints as bands, days off as dots, person-days at the edge.
/// Click selects a day, double-click opens it, dragging marks a custom sprint.
struct MonthView: View {
    @Environment(AppState.self) private var appState
    let panel: PanelModel

    @State private var dragStart: Date?
    @State private var dragEnd: Date?
    @State private var lastClick: (day: Date, time: Date)?

    private static let weekWidth: CGFloat = 28
    private static let rowHeight: CGFloat = 38
    private static let rowSpacing: CGFloat = 4

    /// Without the person-days column, the days use the full width.
    private var dayWidth: CGFloat {
        appState.sprintEnabled && !appState.teams.isEmpty ? 47 : (Theme.contentWidth - Self.weekWidth) / 7
    }

    var body: some View {
        let weeks = panel.weeks
        let selected = appState.sprint(at: panel.selectedDay)
        VStack(alignment: .leading, spacing: 4) {
            header
            HStack(alignment: .top, spacing: 0) {
                VStack(spacing: Self.rowSpacing) {
                    ForEach(weeks, id: \.first) { week in
                        Text("\(Self.calendarWeek(of: week[0]))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            // Level with the day numbers, which sit above the dots.
                            .padding(.bottom, 6)
                            .frame(width: Self.weekWidth, height: Self.rowHeight, alignment: .leading)
                    }
                }
                days(weeks, selected: selected)
                if appState.sprintEnabled, !appState.teams.isEmpty {
                    capacities(weeks, selected: selected)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .task(id: panel.displayedMonth) { appState.loadHolidays(showing: [weeks[0][0], weeks[5][6]]) }
    }

    private var header: some View {
        HStack(spacing: 0) {
            Text("CW")
                .frame(width: Self.weekWidth, alignment: .leading)
            ForEach(panel.weeks[0], id: \.self) { day in
                Text(DateText.string(day, template: "ccc"))
                    .frame(width: dayWidth)
            }
            if appState.sprintEnabled, !appState.teams.isEmpty {
                Text("P-days")
                    .padding(.leading, 10)
                    .help("Person-days available in the sprint")
            }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .lineLimit(1)
        .accessibilityHidden(true)
    }

    // MARK: - Days

    private func days(_ weeks: [[Date]], selected: Sprint) -> some View {
        let sprints = sprintsByDay(weeks)
        return VStack(spacing: Self.rowSpacing) {
            ForEach(weeks, id: \.first) { week in
                HStack(spacing: 0) {
                    ForEach(week, id: \.self) { day in
                        dayCell(day, week: week, sprint: sprints[day], selected: selected)
                    }
                }
            }
        }
        .contentShape(Rectangle())
        .gesture(selection(weeks))
    }

    private func dayCell(_ day: Date, week: [Date], sprint: Sprint?, selected: Sprint) -> some View {
        let isToday = day == appState.today
        let isSelected = day == panel.selectedDay
        let isMarked = isMarked(day)
        let isWeekend = day == week[5] || day == week[6]
        let isOtherMonth = !Calendar.current.isDate(day, equalTo: panel.displayedMonth, toGranularity: .month)
        let off = appState.worldClocks.compactMap { clock in
            appState.dayOffReason(for: clock, on: day).map { (name: clock.label, reason: $0) }
        }

        return VStack(spacing: 0) {
            Text("\(Calendar.current.component(.day, from: day))")
                .monospacedDigit()
                .fontWeight(isToday ? .semibold : .regular)
                .foregroundStyle(isToday || isMarked ? Theme.onAccent : (isWeekend || isOtherMonth ? .secondary : .primary))
                .frame(width: 25, height: 25)
                .background {
                    if isToday && !isMarked { Circle().fill(Theme.accent) }
                }
                .overlay {
                    if isSelected && !isToday && !isMarked { Circle().strokeBorder(Theme.accent, lineWidth: 2) }
                }
            HStack(spacing: 2) {
                ForEach(0..<min(off.count, 4), id: \.self) { _ in
                    Circle().fill(Theme.off).frame(width: 5, height: 5)
                }
            }
            .frame(height: 6)
        }
        .opacity(isOtherMonth && !isMarked ? 0.6 : 1)
        .frame(width: dayWidth, height: Self.rowHeight)
        .background { band(day, week: week, sprint: sprint, selected: selected, isMarked: isMarked) }
        .help(off.map { "\($0.name): \($0.reason)" }.joined(separator: "\n"))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(DateText.string(day, template: "EEEEdMMMM"))
        .accessibilityValue(off.map { "\($0.name): \($0.reason)" }.joined(separator: ", "))
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction { panel.select(day) }
    }

    @ViewBuilder
    private func band(_ day: Date, week: [Date], sprint: Sprint?, selected: Sprint, isMarked: Bool) -> some View {
        if isMarked {
            let calendar = Calendar.current
            let isStart = day == week[0] || !self.isMarked(calendar.date(byAdding: .day, value: -1, to: day) ?? day)
            let isEnd = day == week[6] || !self.isMarked(calendar.date(byAdding: .day, value: 1, to: day) ?? day)
            bandShape(isStart: isStart, isEnd: isEnd).fill(Theme.accent)
        } else if appState.sprintEnabled, let sprint {
            let calendar = Calendar.current
            let isStart = day == week[0] || calendar.isDate(day, inSameDayAs: sprint.startDate)
            let isEnd = day == week[6] || calendar.isDate(day, inSameDayAs: sprint.endDate)
            let isEven = sprint.isCustom || appState.regularSprintIndex(at: day).isMultiple(of: 2)
            bandShape(isStart: isStart, isEnd: isEnd)
                .fill(sprint.isSame(as: selected) ? Theme.band : (isEven ? Theme.bandNeutral : Theme.bandQuiet))
        }
    }

    private func bandShape(isStart: Bool, isEnd: Bool) -> UnevenRoundedRectangle {
        UnevenRoundedRectangle(
            topLeadingRadius: isStart ? 10 : 0, bottomLeadingRadius: isStart ? 10 : 0,
            bottomTrailingRadius: isEnd ? 10 : 0, topTrailingRadius: isEnd ? 10 : 0
        )
    }

    /// The sprint of every visible day, looked up once per sprint.
    private func sprintsByDay(_ weeks: [[Date]]) -> [Date: Sprint] {
        guard appState.sprintEnabled else { return [:] }
        var result: [Date: Sprint] = [:]
        var current: Sprint?
        for day in weeks.joined() {
            if current?.contains(day) != true { current = appState.sprint(at: day) }
            result[day] = current
        }
        return result
    }

    // MARK: - Person-days

    private func capacities(_ weeks: [[Date]], selected: Sprint) -> some View {
        let sprints = sprintsByDay(weeks)
        var shown: [Sprint] = []
        // Each sprint is labelled in the first visible week it appears in.
        let labels = weeks.map { week -> Sprint? in
            let sprint = week.compactMap { sprints[$0] }.first { sprint in
                !shown.contains { $0.isSame(as: sprint) } && !sprint.workdays().isEmpty
            }
            if let sprint { shown.append(sprint) }
            return sprint
        }
        return VStack(spacing: Self.rowSpacing) {
            ForEach(Array(labels.enumerated()), id: \.offset) { _, sprint in
                Group {
                    if let sprint {
                        capacityButton(sprint, isSelected: sprint.isSame(as: selected))
                    } else {
                        Color.clear
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(height: Self.rowHeight)
            }
        }
    }

    private func capacityButton(_ sprint: Sprint, isSelected: Bool) -> some View {
        let capacity = appState.capacity(of: sprint)
        return Button {
            panel.reveal(sprint.workdays().first ?? sprint.startDate)
            appState.panelMode = .sprint
        } label: {
            VStack(alignment: .leading, spacing: -1) {
                Text("\(capacity.available)")
                    .font(.title3.weight(isSelected ? .semibold : .medium))
                    .foregroundStyle(isSelected ? .primary : .secondary)
                if capacity.lost > 0 {
                    Text("−\(capacity.lost)")
                        .font(.caption)
                        .foregroundStyle(Theme.offText)
                }
            }
            .monospacedDigit()
            .padding(.leading, 10)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("Show this sprint")
        .accessibilityLabel("\(sprint.dateRangeText): \(capacity.available) of \(capacity.total) person-days")
    }

    // MARK: - Clicking and dragging

    private func selection(_ weeks: [[Date]]) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                guard let start = day(at: value.startLocation, in: weeks) else { return }
                dragStart = start
                dragEnd = day(at: value.location, in: weeks) ?? dragEnd ?? start
            }
            .onEnded { _ in
                defer { dragStart = nil; dragEnd = nil }
                guard let start = dragStart, let end = dragEnd else { return }
                if start != end, appState.sprintEnabled {
                    panel.isEditingSprint = false
                    panel.draft = min(start, end)...max(start, end)
                } else {
                    click(end)
                }
            }
    }

    private func click(_ day: Date) {
        let now = Date()
        if let lastClick, lastClick.day == day, now.timeIntervalSince(lastClick.time) < NSEvent.doubleClickInterval {
            panel.reveal(day)
            appState.panelMode = .day
        } else {
            panel.select(day)
        }
        lastClick = (day, now)
    }

    private func day(at point: CGPoint, in weeks: [[Date]]) -> Date? {
        let column = Int((point.x / dayWidth).rounded(.down))
        let row = Int((point.y / (Self.rowHeight + Self.rowSpacing)).rounded(.down))
        guard weeks.indices.contains(row), weeks[row].indices.contains(column) else { return nil }
        return weeks[row][column]
    }

    private func isMarked(_ day: Date) -> Bool {
        if let start = dragStart, let end = dragEnd, start != end, appState.sprintEnabled {
            return !(day < min(start, end)) && !(max(start, end) < day)
        }
        guard let draft = panel.draft else { return false }
        return !(day < draft.lowerBound) && !(draft.upperBound < day)
    }

    private static func calendarWeek(of monday: Date) -> Int {
        Calendar(identifier: .iso8601).component(.weekOfYear, from: monday)
    }
}
