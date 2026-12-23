import AppKit
import SwiftUI

/// Time-related texts for one place.
struct PlaceTime {
    let clock: WorldClock
    let date: Date
    let format: String

    var text: String {
        guard let timeZone = clock.timeZone else { return "—" }
        let formatter = DateFormatter()
        formatter.locale = FormatOptions.appLocale
        formatter.dateFormat = format
        formatter.timeZone = timeZone
        return formatter.string(from: date)
    }

    var isDaytime: Bool {
        guard let timeZone = clock.timeZone else { return true }
        let hour = Calendar.current.dateComponents(in: timeZone, from: date).hour ?? 12
        return hour >= 7 && hour < 19
    }

    /// Difference to local time in minutes.
    var offsetMinutes: Int {
        guard let timeZone = clock.timeZone else { return 0 }
        return (timeZone.secondsFromGMT(for: date) - TimeZone.current.secondsFromGMT(for: date)) / 60
    }

    var offsetText: String {
        let minutes = offsetMinutes
        guard minutes != 0 else { return String(localized: "Same time") }
        let hours = (Double(abs(minutes)) / 60).formatted(.number.precision(.fractionLength(0...2)).locale(FormatOptions.appLocale))
        return String(localized: "\((minutes > 0 ? "+" : "−") + hours) h")
    }

    /// "Tomorrow" or "Yesterday" when the date there differs from the one here.
    var dayBadge: String? {
        guard let timeZone = clock.timeZone else { return nil }
        let calendar = Calendar.current
        let there = calendar.dateComponents(in: timeZone, from: date)
        guard let thereDay = calendar.date(from: DateComponents(year: there.year, month: there.month, day: there.day)) else { return nil }
        switch calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: thereDay).day {
        case 1: return String(localized: "Tomorrow")
        case -1: return String(localized: "Yesterday")
        default: return nil
        }
    }
}

/// Flag and name, plus a badge when it's already tomorrow (or still yesterday) there.
struct PlaceName: View {
    let clock: WorldClock
    var badge: String? = nil

    var body: some View {
        HStack(spacing: 4) {
            Text(clock.flagEmoji ?? "🌐")
                .font(.caption)
            Text(clock.label)
                .lineLimit(1)
                .truncationMode(.tail)
            if let badge {
                Text(badge)
                    .font(.caption2)
                    .lineLimit(1)
                    .padding(.horizontal, 4)
                    .background(.fill.secondary, in: Capsule())
                    .layoutPriority(1)
            }
        }
        .help(clock.label)
    }
}

/// A time that is copied when clicked, exactly as shown.
struct TimeCopyButton: View {
    let text: String
    var font: Font = .title2

    @State private var isHovering = false
    @State private var showsCopied = false
    @State private var reset: Task<Void, Never>?

    var body: some View {
        Button(action: copy) {
            Text(text)
                .font(font.monospacedDigit())
                // Hidden, not removed, so nothing moves.
                .opacity(showsCopied ? 0 : 1)
                .overlay(alignment: .leading) {
                    if showsCopied {
                        Image(systemName: "checkmark")
                            .foregroundStyle(.green)
                    }
                }
                .padding(.horizontal, 4)
                .background(isHovering ? AnyShapeStyle(.fill.secondary) : AnyShapeStyle(.clear), in: RoundedRectangle(cornerRadius: 5))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // Keep the digits aligned with the text above despite the hover padding.
        .padding(.leading, -4)
        .onHover { isHovering = $0 }
        .help("Copy time")
        .accessibilityLabel(showsCopied ? Text("Copied") : Text(text))
        .accessibilityHint(Text("Copy time"))
    }

    private func copy() {
        Self.copy(text, to: .general)
        showsCopied = true
        reset?.cancel()
        reset = Task {
            try? await Task.sleep(for: .seconds(1.2))
            guard !Task.isCancelled else { return }
            showsCopied = false
        }
    }

    static func copy(_ text: String, to pasteboard: NSPasteboard) {
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
    }
}

struct TeamSizeStepper: View {
    @Environment(AppState.self) private var appState
    let clock: WorldClock

    var body: some View {
        HStack(spacing: 0) {
            button("minus", change: -1, label: Text("Fewer people in \(clock.label)"))
            Text("\(clock.teamSize)")
                .font(.callout.weight(.semibold).monospacedDigit())
                .frame(minWidth: 20)
            button("plus", change: 1, label: Text("More people in \(clock.label)"))
        }
        .background(.fill.secondary, in: RoundedRectangle(cornerRadius: 7))
    }

    private func button(_ symbol: String, change: Int, label: Text) -> some View {
        Button {
            appState.setTeamSize(clock.teamSize + change, for: clock)
        } label: {
            Image(systemName: symbol)
                .font(.caption.weight(.semibold))
                .frame(width: 24, height: 22)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .buttonRepeatBehavior(.enabled)
        .accessibilityLabel(label)
    }
}

/// The clocks below the calendar. Dark tiles are places where it is night.
struct ClockTiles: View {
    @Environment(AppState.self) private var appState
    let isEditing: Bool

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 3)

    var body: some View {
        LazyVGrid(columns: columns, spacing: 8) {
            ForEach(appState.worldClocks) { clock in
                tile(clock)
            }
        }
    }

    private func tile(_ clock: WorldClock) -> some View {
        let time = PlaceTime(clock: clock, date: appState.currentDate, format: appState.worldClockFormat)
        return VStack(alignment: .leading, spacing: 1) {
            PlaceName(clock: clock, badge: time.dayBadge)
            TimeCopyButton(text: time.text)
            if isEditing {
                TeamSizeStepper(clock: clock)
                    .padding(.top, 3)
            } else {
                Text(detail(clock, time))
                    .font(.caption)
                    .opacity(0.75)
                    .lineLimit(1)
            }
        }
        .foregroundStyle(time.isDaytime ? AnyShapeStyle(.primary) : AnyShapeStyle(Theme.onNight))
        // Text and controls on night tiles need the dark variants in light mode, too.
        .transformEnvironment(\.colorScheme) { if !time.isDaytime { $0 = .dark } }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(time.isDaytime ? AnyShapeStyle(.fill.quaternary) : AnyShapeStyle(Theme.night), in: RoundedRectangle(cornerRadius: 12))
        .help(nextHoliday(clock) ?? "")
    }

    private func detail(_ clock: WorldClock, _ time: PlaceTime) -> String {
        guard appState.sprintEnabled, clock.teamSize > 0 else { return time.offsetText }
        return time.offsetText + " · " + String(localized: "\(clock.teamSize) people")
    }

    private func nextHoliday(_ clock: WorldClock) -> String? {
        guard let holiday = appState.holidayService.nextHoliday(for: clock, on: appState.today),
              let date = MenuBarPanel.date(fromDayKey: holiday.date) else { return nil }
        return String(localized: "Next holiday: \(DateText.string(date, template: "EEEdMMM")), \(holiday.localName)")
    }
}
