import SwiftUI

struct SprintView: View {
    @Environment(AppState.self) private var appState
    @State private var offset: Int = 0

    private var sprint: Sprint {
        appState.sprint(offsetFromCurrent: offset, reference: appState.currentDate)
    }

    private var offices: [WorldClock] {
        appState.worldClocks.filter { $0.teamSize > 0 }
    }

    var body: some View {
        VStack(spacing: 10) {
            header

            if offices.isEmpty {
                ContentUnavailableView(
                    "No offices",
                    systemImage: "person.2",
                    description: Text("Add a world clock with a team size in Settings → World Clocks.")
                )
                .frame(minHeight: 120)
            } else {
                grid
                Divider()
                Text(capacityText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
        .onAppear {
            appState.refreshHolidays()
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 8) {
            Button {
                offset -= 1
            } label: {
                Image(systemName: "chevron.left")
            }
            .buttonStyle(.plain)

            VStack(spacing: 1) {
                Text(sprint.dateRangeText)
                    .font(.headline)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)

            Button {
                offset += 1
            } label: {
                Image(systemName: "chevron.right")
            }
            .buttonStyle(.plain)

            Button {
                offset = 0
            } label: {
                Image(systemName: "arrow.uturn.backward")
                    .font(.caption)
            }
            .buttonStyle(.plain)
            .help("Back to current sprint")
            .opacity(offset == 0 ? 0 : 1)
            .disabled(offset == 0)
            .allowsHitTesting(offset != 0)
        }
    }

    private var subtitle: String {
        if let name = sprint.name, !name.isEmpty { return name }
        if sprint.isCustom { return String(localized: "Custom sprint") }
        return " " // reserve a line so the grid doesn't shift
    }

    // MARK: - Grid

    private var workdays: [Date] {
        sprint.workdays()
    }

    private var grid: some View {
        let days = workdays
        return Grid(horizontalSpacing: 4, verticalSpacing: 4) {
            GridRow {
                Text("")
                    .gridColumnAlignment(.leading)
                ForEach(days, id: \.self) { day in
                    VStack(spacing: 0) {
                        Text(weekdayLetter(day))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Text(dayNumber(day))
                            .font(.caption2.weight(.medium))
                    }
                    .frame(width: 22)
                    .padding(.leading, weekBreakPadding(before: day, in: days))
                }
            }

            ForEach(offices) { clock in
                GridRow {
                    HStack(spacing: 4) {
                        Text(clock.flagEmoji ?? "🌐")
                            .font(.body)
                        Text(clock.label)
                            .font(.caption)
                            .lineLimit(1)
                        Text("·")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Text("\(clock.teamSize)")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    // Let the name column take the spare width so the day columns
                    // sit flush right instead of leaving a gap on the left.
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .gridColumnAlignment(.leading)

                    ForEach(days, id: \.self) { day in
                        cell(for: clock, day: day)
                            .frame(width: 22, height: 18)
                            .padding(.leading, weekBreakPadding(before: day, in: days))
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func cell(for clock: WorldClock, day: Date) -> some View {
        if let name = holidayName(for: clock, on: day) {
            Image(systemName: "xmark")
                .font(.caption2.weight(.bold))
                .foregroundStyle(.red)
                .help(name)
        } else {
            Circle()
                .fill(.secondary.opacity(0.5))
                .frame(width: 5, height: 5)
        }
    }

    /// Extra space before the first workday of a new week, so the week break is visible.
    private func weekBreakPadding(before day: Date, in days: [Date]) -> CGFloat {
        guard let index = days.firstIndex(of: day), index > 0 else { return 0 }
        let calendar = Sprint.mondayCalendar
        let previous = days[index - 1]
        let sameWeek = calendar.isDate(previous, equalTo: day, toGranularity: .weekOfYear)
        return sameWeek ? 0 : 8
    }

    // MARK: - Data helpers

    private func sprintRange() -> ClosedRange<Date> {
        let calendar = Sprint.mondayCalendar
        let start = calendar.startOfDay(for: sprint.startDate)
        let end = calendar.startOfDay(for: sprint.endDate)
        return start...max(start, end)
    }

    private func holidaysByOffice() -> [UUID: [Date: String]] {
        let range = sprintRange()
        var result: [UUID: [Date: String]] = [:]
        for clock in offices {
            let entries = appState.holidayService.holidays(for: clock, in: range)
            var map: [Date: String] = [:]
            for entry in entries {
                map[entry.date] = entry.name
            }
            result[clock.id] = map
        }
        return result
    }

    private func holidayName(for clock: WorldClock, on day: Date) -> String? {
        let range = sprintRange()
        let entries = appState.holidayService.holidays(for: clock, in: range)
        return entries.first(where: { $0.date == day })?.name
    }

    private var capacityText: String {
        let days = workdays
        let totalCapacity = days.count * offices.reduce(0) { $0 + $1.teamSize }
        var lostDays = 0
        let range = sprintRange()
        for clock in offices {
            let holidays = appState.holidayService.holidays(for: clock, in: range)
            let workdaySet = Set(days)
            let lost = holidays.filter { workdaySet.contains($0.date) }.count
            lostDays += lost * clock.teamSize
        }
        let available = totalCapacity - lostDays
        return String(localized: "Capacity: \(available) / \(totalCapacity) person-days")
    }

    private func weekdayLetter(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: Locale.preferredLanguages[0])
        formatter.dateFormat = "EEEEEE" // two letters ("Mo", "Di") — single letters are ambiguous in German
        return formatter.string(from: date)
    }

    private func dayNumber(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "d"
        return formatter.string(from: date)
    }
}
