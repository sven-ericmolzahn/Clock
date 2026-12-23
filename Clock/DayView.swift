import SwiftUI

/// The timeline in hours: when people sleep, are awake and work, seen from here.
/// Drag the line, or type a time, to read it everywhere at once.
struct DayView: View {
    @Environment(AppState.self) private var appState
    @Bindable var panel: PanelModel

    private static let labelHeight: CGFloat = 22
    private static let axisHeight: CGFloat = 18

    var body: some View {
        if appState.worldClocks.isEmpty {
            ContentUnavailableView(
                "No World Clocks",
                systemImage: "globe",
                description: Text("Add a world clock in Settings.")
            )
            .frame(height: 180)
        } else {
            let moment = panel.moment(now: appState.currentDate)
            VStack(spacing: 8) {
                timeField
                VStack(spacing: 0) {
                    Color.clear.frame(height: Self.labelHeight)
                    PanelRows(count: appState.worldClocks.count) {
                        ForEach(appState.worldClocks) { clock in
                            row(clock, moment: moment)
                        }
                    }
                    axis
                }
                .overlay(alignment: .topTrailing) { timeLine(minute: PanelModel.minuteOfDay(moment)) }
                legend
            }
            .task(id: panel.selectedDay) { appState.loadHolidays(showing: [panel.selectedDay]) }
        }
    }

    private var isWeekend: Bool { Calendar.current.isDateInWeekend(panel.selectedDay) }

    // MARK: - Typing a time

    private var timeField: some View {
        HStack(spacing: 6) {
            Image(systemName: "arrow.right.arrow.left.circle")
                .foregroundStyle(panel.timeInput.isEmpty ? AnyShapeStyle(.secondary) : AnyShapeStyle(Theme.accent))
            TextField("Convert a time (e.g. 15:00)", text: $panel.timeInput)
                .textFieldStyle(.plain)
            if !panel.timeInput.isEmpty, panel.minute == nil {
                Image(systemName: "exclamationmark.circle")
                    .foregroundStyle(.red)
                    .help("Not a time")
            }
            if panel.minute != nil || !panel.timeInput.isEmpty {
                Button("Now") {
                    panel.timeInput = ""
                    panel.minute = nil
                }
                .buttonStyle(PanelButtonStyle())
            }
        }
        .padding(.horizontal, 8)
        .frame(height: 32)
        .background(.fill.quaternary, in: RoundedRectangle(cornerRadius: 8))
    }

    // MARK: - Places

    private func row(_ clock: WorldClock, moment: Date) -> some View {
        let time = PlaceTime(clock: clock, date: moment, format: appState.worldClockFormat)
        let isOff = appState.dayOffReason(for: clock, on: panel.selectedDay) != nil
        return HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 0) {
                PlaceName(clock: clock, badge: time.dayBadge)
                TimeCopyButton(text: time.text, font: .title3)
            }
            .frame(width: Theme.nameWidth, alignment: .leading)

            track(offset: noonOffset(clock), isOff: isOff)
        }
        .frame(height: PanelRows<EmptyView>.rowHeight)
        .help(appState.dayOffReason(for: clock, on: panel.selectedDay).map { "\(clock.label): \($0)" } ?? "")
    }

    /// Offset at noon, so a clock change during the night doesn't shift the whole day.
    private func noonOffset(_ clock: WorldClock) -> Int {
        let noon = Calendar.current.date(bySettingHour: 12, minute: 0, second: 0, of: panel.selectedDay) ?? panel.selectedDay
        return PlaceTime(clock: clock, date: noon, format: "").offsetMinutes
    }

    private func track(offset: Int, isOff: Bool) -> some View {
        Canvas { context, size in
            let scale = size.width / CGFloat(DayTimeline.minutesPerDay)
            for segment in DayTimeline.segments(offset: offset) {
                let rect = CGRect(
                    x: CGFloat(segment.start) * scale, y: 0,
                    width: CGFloat(segment.end - segment.start) * scale - 1, height: size.height
                )
                context.fill(Path(rect), with: .color(color(segment.phase, isOff: isOff)))
            }
        }
        .frame(width: Theme.trackWidth, height: 32)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .accessibilityHidden(true)
    }

    private func color(_ phase: DayTimeline.Phase, isOff: Bool) -> Color {
        switch phase {
        case .night: Theme.night
        case .awake: Theme.band
        case .work: isWeekend ? Theme.band : (isOff ? Theme.off : Theme.accent)
        }
    }

    // MARK: - Time line

    private func timeLine(minute: Int) -> some View {
        let x = CGFloat(minute) / CGFloat(DayTimeline.minutesPerDay) * Theme.trackWidth
        return ZStack(alignment: .topLeading) {
            Rectangle()
                .fill(.primary)
                .frame(width: 2)
                .padding(.bottom, Self.axisHeight)
                .offset(x: x - 1)
            Text(localTime(minute))
                .font(.caption.weight(.semibold).monospacedDigit())
                .foregroundStyle(.background)
                .fixedSize()
                .padding(.horizontal, 6)
                .padding(.vertical, 1)
                .background(.primary, in: RoundedRectangle(cornerRadius: 5))
                .frame(width: 80)
                .offset(x: min(max(x, 24), Theme.trackWidth - 24) - 40)
        }
        .frame(width: Theme.trackWidth, alignment: .topLeading)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0).onChanged { value in
                let raw = Double(value.location.x / Theme.trackWidth) * Double(DayTimeline.minutesPerDay)
                setMinute(Int((raw / 15).rounded()) * 15)
            }
        )
        .accessibilityElement()
        .accessibilityLabel("Local time")
        .accessibilityValue(localTime(minute))
        .accessibilityAdjustableAction { direction in
            setMinute(minute + (direction == .increment ? 15 : -15))
        }
    }

    private func setMinute(_ minute: Int) {
        panel.timeInput = ""
        panel.minute = min(max(minute, 0), DayTimeline.minutesPerDay - 15)
    }

    private func localTime(_ minute: Int) -> String {
        Self.localTime(minute, on: panel.selectedDay, format: appState.worldClockFormat)
    }

    /// A local time in the user's world clock format.
    static func localTime(_ minute: Int, on day: Date, format: String) -> String {
        let minute = DayTimeline.wrap(minute)
        let formatter = DateFormatter()
        formatter.locale = FormatOptions.appLocale
        // Only the 12/24-hour choice matters here, not weekday or date.
        formatter.setLocalizedDateFormatFromTemplate(format.contains("a") ? "hmma" : "Hmm")
        return formatter.string(from: Calendar.current.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: day) ?? day)
    }

    private var axis: some View {
        HStack(spacing: 8) {
            Color.clear.frame(width: Theme.nameWidth, height: 1)
            ZStack(alignment: .topLeading) {
                ForEach([6, 12, 18], id: \.self) { hour in
                    Text(appState.worldClockFormat.contains("a") ? localTime(hour * 60).replacingOccurrences(of: ":00", with: "") : "\(hour)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .fixedSize()
                        .frame(width: 60)
                        .offset(x: CGFloat(hour) / 24 * Theme.trackWidth - 30)
                }
            }
            .frame(width: Theme.trackWidth, height: Self.axisHeight, alignment: .bottomLeading)
        }
        .accessibilityHidden(true)
    }

    private var legend: some View {
        HStack(spacing: 14) {
            legendItem(Theme.accent, "Work")
            legendItem(Theme.band, "Awake")
            legendItem(Theme.night, "Night")
            if appState.worldClocks.contains(where: { appState.dayOffReason(for: $0, on: panel.selectedDay) != nil }) {
                legendItem(Theme.off, "Team off")
            }
            Spacer()
        }
        .font(.caption)
        .foregroundStyle(.secondary)
    }

    private func legendItem(_ color: Color, _ label: LocalizedStringKey) -> some View {
        HStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 3).fill(color).frame(width: 10, height: 10)
            Text(label)
        }
    }
}

/// Below the hours: who can meet when, and who is off.
struct DayBox: View {
    @Environment(AppState.self) private var appState
    let panel: PanelModel

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if Calendar.current.isDateInWeekend(panel.selectedDay) {
                Text("It's the weekend.")
                    .foregroundStyle(.secondary)
            } else {
                let shared = sharedHours
                if shared.isEmpty {
                    if appState.worldClocks.count > 1 {
                        Text("No shared working hours on this day.")
                            .foregroundStyle(.secondary)
                    }
                } else {
                    ForEach(Array(shared.prefix(2).enumerated()), id: \.offset) { _, hours in
                        Text("\(Text(hours.names.formatted(.list(type: .and).locale(FormatOptions.appLocale))).bold()) work together from \(time(hours.start)) to \(time(hours.end))")
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            DaysOffList(day: panel.selectedDay)
        }
        .panelBox()
    }

    private var sharedHours: [DayTimeline.SharedHours] {
        let noon = Calendar.current.date(bySettingHour: 12, minute: 0, second: 0, of: panel.selectedDay) ?? panel.selectedDay
        return DayTimeline.sharedWorkHours(
            appState.worldClocks
                .filter { appState.dayOffReason(for: $0, on: panel.selectedDay) == nil }
                .map { .init(name: $0.label, offset: PlaceTime(clock: $0, date: noon, format: "").offsetMinutes) }
        )
    }

    private func time(_ minute: Int) -> String {
        DayView.localTime(minute, on: panel.selectedDay, format: appState.worldClockFormat)
    }
}

/// "Berlin off: Christmas Day" for every place that is off on `day`.
struct DaysOffList: View {
    @Environment(AppState.self) private var appState
    let day: Date

    var body: some View {
        ForEach(appState.worldClocks) { clock in
            if let reason = appState.dayOffReason(for: clock, on: day) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Circle().fill(Theme.off).frame(width: 7, height: 7)
                    Text("\(clock.label) off: \(reason)")
                }
            }
        }
    }
}
