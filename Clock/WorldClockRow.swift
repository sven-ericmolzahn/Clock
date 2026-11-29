import SwiftUI

struct WorldClockRow: View {
    @Environment(AppState.self) private var appState
    let clock: WorldClock
    var overrideDate: Date? = nil

    private var displayDate: Date {
        overrideDate ?? appState.currentDate
    }

    private var isConverting: Bool {
        overrideDate != nil
    }

    var body: some View {
        HStack(spacing: 10) {
            // Flag + day/night icon
            VStack(spacing: 2) {
                Text(clock.flagEmoji ?? "🌐")
                    .font(.title3)
                // Neutral colour: the panel reserves colour for today (red),
                // holidays (orange) and converted times (accent).
                Image(systemName: isDaytime ? "sun.max.fill" : "moon.fill")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .frame(width: 30)

            // Label, offset, day badge, holiday
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Text(clock.label)
                        .font(.headline)
                    if let badge = dayBadge {
                        Text(badge)
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(.fill.tertiary, in: Capsule())
                    }
                }
                Text(utcOffsetText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if !isConverting, let holiday = nextHoliday {
                    let holidayText = "\(holidayDateText(holiday.date)) — \(holiday.localName)"
                    Text(holidayText)
                        .font(.caption)
                        .foregroundStyle(.orange)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .help(holidayText)
                }
            }
            Spacer(minLength: 8)
            // System font with fixed-width digits, matching the rest of the panel.
            Text(formattedTime)
                .font(.title2.monospacedDigit())
                .foregroundStyle(isConverting ? Color.accentColor : .primary)
                .layoutPriority(1)
        }
        .onAppear {
            appState.holidayService.fetchIfNeeded(for: clock)
        }
    }

    // MARK: - Day/Night

    private var isDaytime: Bool {
        guard let tz = clock.timeZone else { return true }
        let calendar = Calendar.current
        let components = calendar.dateComponents(in: tz, from: displayDate)
        let hour = components.hour ?? 12
        return hour >= 6 && hour < 20
    }

    // MARK: - Tomorrow/Yesterday badge

    private var dayBadge: String? {
        guard let tz = clock.timeZone else { return nil }
        let calendar = Calendar.current
        let referenceDate = isConverting ? displayDate : appState.currentDate
        let localDay = calendar.startOfDay(for: referenceDate)
        let remoteComponents = calendar.dateComponents(in: tz, from: referenceDate)
        guard let remoteDate = calendar.date(from: remoteComponents) else { return nil }
        let remoteDay = calendar.startOfDay(for: remoteDate)
        let diff = calendar.dateComponents([.day], from: localDay, to: remoteDay).day ?? 0
        switch diff {
        case 1: return String(localized: "Tomorrow")
        case -1: return String(localized: "Yesterday")
        default: return nil
        }
    }

    // MARK: - Helpers

    private var nextHoliday: PublicHoliday? {
        appState.holidayService.nextHoliday(for: clock)
    }

    private var formattedTime: String {
        guard let tz = clock.timeZone else { return "—" }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: Locale.preferredLanguages[0])
        formatter.dateFormat = appState.worldClockFormat
        formatter.timeZone = tz
        return formatter.string(from: displayDate)
    }

    private var utcOffsetText: String {
        guard let tz = clock.timeZone else { return "" }
        let localOffset = TimeZone.current.secondsFromGMT(for: displayDate)
        let remoteOffset = tz.secondsFromGMT(for: displayDate)
        let diffSeconds = remoteOffset - localOffset
        if diffSeconds == 0 {
            return String(localized: "Same as local time")
        }
        let hours = diffSeconds / 3600
        let remainingMinutes = abs(diffSeconds % 3600) / 60
        let offset: String
        if remainingMinutes == 0 {
            offset = "\(hours >= 0 ? "+" : "")\(hours)"
        } else {
            offset = "\(diffSeconds >= 0 ? "+" : "-")\(abs(hours)).\(remainingMinutes == 30 ? "5" : "\(remainingMinutes)")"
        }
        return String(localized: "\(offset)h from local")
    }

    private func holidayDateText(_ dateString: String) -> String {
        let inputFormatter = DateFormatter()
        inputFormatter.dateFormat = "yyyy-MM-dd"
        inputFormatter.locale = Locale(identifier: "en_US_POSIX")
        guard let date = inputFormatter.date(from: dateString) else { return dateString }

        let outputFormatter = DateFormatter()
        outputFormatter.locale = Locale(identifier: Locale.preferredLanguages[0])
        outputFormatter.doesRelativeDateFormatting = true
        outputFormatter.dateStyle = .short
        outputFormatter.timeStyle = .none
        return outputFormatter.string(from: date)
    }
}
