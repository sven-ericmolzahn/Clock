import SwiftUI

/// The timeline in days: one row per team, one column per workday.
struct SprintView: View {
    @Environment(AppState.self) private var appState
    let panel: PanelModel

    private static let cellSpacing: CGFloat = 2
    private static let weekGap: CGFloat = 6

    var body: some View {
        let sprint = appState.sprint(at: panel.selectedDay)
        let capacity = appState.capacity(of: sprint)
        let clocks = panel.isEditingSprint ? appState.worldClocks : appState.teams
        Group {
            if clocks.isEmpty {
                ContentUnavailableView(
                    "No teams yet",
                    systemImage: "person.2",
                    description: appState.worldClocks.isEmpty
                        ? Text("Add a world clock in Settings.")
                        : Text("Choose “Adjust” and set how many people work where.")
                )
                .frame(height: 180)
            } else {
                VStack(spacing: 0) {
                    dayHeader(capacity.days)
                    PanelRows(count: clocks.count) {
                        ForEach(clocks) { clock in
                            row(clock, days: capacity.days)
                        }
                    }
                    presence(capacity)
                }
            }
        }
        .task(id: sprint.startDate) { appState.loadHolidays(showing: [sprint.startDate, sprint.endDate]) }
    }

    // MARK: - Columns

    private func cellWidth(_ days: [Date]) -> CGFloat {
        let gaps = days.dropFirst().filter(startsWeek).count
        let free = Theme.trackWidth - CGFloat(max(0, days.count - 1)) * Self.cellSpacing - CGFloat(gaps) * Self.weekGap
        return max(3, free / CGFloat(max(1, days.count)))
    }

    private func startsWeek(_ day: Date) -> Bool {
        Calendar.current.component(.weekday, from: day) == 2
    }

    private func columns<Content: View>(_ days: [Date], @ViewBuilder content: @escaping (Date, CGFloat) -> Content) -> some View {
        let width = cellWidth(days)
        return HStack(spacing: Self.cellSpacing) {
            ForEach(days, id: \.self) { day in
                content(day, width)
                    .frame(width: width)
                    .padding(.leading, day != days.first && startsWeek(day) ? Self.weekGap : 0)
            }
        }
        .frame(width: Theme.trackWidth, alignment: .leading)
    }

    private func dayHeader(_ days: [Date]) -> some View {
        HStack(spacing: 8) {
            Color.clear.frame(width: Theme.nameWidth, height: 1)
            columns(days) { day, width in
                let isToday = day == appState.today
                // In long sprints only the start of each week is labelled.
                if width >= 12 || startsWeek(day) || day == days.first {
                    Button {
                        panel.reveal(day)
                        appState.panelMode = .day
                    } label: {
                        VStack(spacing: 0) {
                            Text(DateText.string(day, template: width >= 22 ? "cccccc" : "ccccc"))
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                            Text("\(Calendar.current.component(.day, from: day))")
                                .font(width >= 18 ? .callout.weight(.medium) : .system(size: 9.5, weight: .medium))
                                .monospacedDigit()
                                .foregroundStyle(isToday ? Theme.onAccent : .primary)
                                .padding(.horizontal, width >= 22 ? 3 : 1)
                                .background { if isToday { RoundedRectangle(cornerRadius: 5).fill(Theme.accent) } }
                        }
                        .fixedSize()
                        .frame(width: width)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help("Show this day")
                    .accessibilityLabel(DateText.string(day, template: "EEEEdMMMM"))
                } else {
                    Color.clear.frame(height: 1)
                }
            }
        }
        .frame(height: 34)
    }

    // MARK: - Teams

    private func row(_ clock: WorldClock, days: [Date]) -> some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                PlaceName(clock: clock)
                if panel.isEditingSprint {
                    TeamSizeStepper(clock: clock)
                } else {
                    Text(PlaceTime(clock: clock, date: appState.currentDate, format: appState.worldClockFormat).text
                        + " · " + String(localized: "\(clock.teamSize) people"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                        .lineLimit(1)
                }
            }
            .frame(width: Theme.nameWidth, alignment: .leading)

            columns(days) { day, width in
                cell(clock, day: day, width: width)
            }
        }
        .frame(height: PanelRows<EmptyView>.rowHeight)
    }

    private func cell(_ clock: WorldClock, day: Date, width: CGFloat) -> some View {
        let reason = appState.dayOffReason(for: clock, on: day)
        return Button {
            withAnimation(.snappy(duration: 0.15)) { appState.toggleDayOff(for: clock, on: day) }
        } label: {
            RoundedRectangle(cornerRadius: 4)
                .fill(reason == nil ? Theme.band : Theme.off)
                .overlay {
                    if reason != nil, width >= 24 {
                        Text("off")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Theme.onOff)
                            .minimumScaleFactor(0.7)
                            .lineLimit(1)
                    }
                }
                .frame(height: 32)
                .opacity(day < appState.today ? 0.55 : 1)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(reason.map { "\(clock.label): \($0)" } ?? String(localized: "Click to mark \(clock.label) as off"))
        .accessibilityLabel("\(clock.label), \(DateText.string(day, template: "EEEEdMMMM"))")
        .accessibilityValue(reason ?? String(localized: "Working"))
    }

    // MARK: - People per day

    private func presence(_ capacity: SprintCapacity) -> some View {
        HStack(alignment: .bottom, spacing: 8) {
            Text("Present")
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(width: Theme.nameWidth, alignment: .leading)
            columns(capacity.days) { day, width in
                let people = capacity.present(on: day)
                VStack(spacing: 2) {
                    Text("\(people)")
                        .font(width >= 18 ? .caption.weight(.semibold) : .system(size: 9, weight: .semibold))
                        .monospacedDigit()
                        .fixedSize()
                        .opacity(width >= 12 || startsWeek(day) ? 1 : 0)
                    UnevenRoundedRectangle(topLeadingRadius: 3, topTrailingRadius: 3)
                        .fill(Theme.accent)
                        .frame(height: capacity.teamSize > 0 ? 24 * CGFloat(people) / CGFloat(capacity.teamSize) : 0)
                }
                .frame(width: width, height: 42, alignment: .bottom)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(DateText.string(day, template: "EEEEdMMMM"))
                .accessibilityValue("\(people) people")
            }
        }
        .padding(.top, 2)
    }
}

/// Rows of the timeline; scrolls when there are more than fit comfortably.
struct PanelRows<Content: View>: View {
    static var rowHeight: CGFloat { 48 }
    private static var maxVisible: Int { 7 }

    let count: Int
    @ViewBuilder let content: Content

    var body: some View {
        if count > Self.maxVisible {
            ScrollView {
                VStack(spacing: 0) { content }
            }
            .scrollIndicators(.automatic)
            .frame(height: (CGFloat(Self.maxVisible) + 0.5) * Self.rowHeight)
        } else {
            VStack(spacing: 0) { content }
        }
    }
}
