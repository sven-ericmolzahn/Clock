import Foundation

/// A simple, option-based description of a clock format ("show weekday, show
/// time in 24-hour style, ...") that turns into a locale-appropriate ICU pattern.
/// The settings UI edits these options; the stored value stays a plain pattern
/// string, so a hand-written custom format keeps working.
struct FormatOptions: Hashable {
    enum DateStyle: CaseIterable, Hashable { case off, numeric, month }
    enum WeekdayStyle: CaseIterable, Hashable { case off, short, full }
    enum TimeStyle: CaseIterable, Hashable { case off, hours24, hours12 }

    var date: DateStyle = .off
    var weekday: WeekdayStyle = .off
    var calendarWeek = false
    var time: TimeStyle = .hours24
    var seconds = false

    static let `default` = FormatOptions()

    /// The language the app formats dates in (same as the menu bar text).
    static var appLocale: Locale {
        Locale(identifier: Locale.preferredLanguages.first ?? "en")
    }

    /// Builds the ICU pattern. Date and time are localized separately and joined
    /// with a space: a combined template adds words like "at"/"um", which are too
    /// long for the menu bar.
    func pattern(locale: Locale = FormatOptions.appLocale, calendarWeekLabel: String) -> String {
        var parts: [String] = []

        if calendarWeek {
            let label = calendarWeekLabel.replacingOccurrences(of: "'", with: "''")
            parts.append("'\(label)' w")
        }

        var dateTemplate = ""
        switch weekday {
        case .off: break
        case .short: dateTemplate += "EEE"
        case .full: dateTemplate += "EEEE"
        }
        switch date {
        case .off: break
        case .numeric: dateTemplate += "dM"
        case .month: dateTemplate += "dMMM"
        }
        if date == .off, weekday != .off {
            // A lone weekday would localize to the standalone form ("So"); use
            // the format form ("So.") so it matches the label in the settings.
            parts.append(dateTemplate)
        } else if !dateTemplate.isEmpty, let datePattern = DateFormatter.dateFormat(fromTemplate: dateTemplate, options: 0, locale: locale) {
            parts.append(datePattern)
        }

        let timeTemplate: String? = switch time {
        case .off: nil
        case .hours24: seconds ? "Hms" : "Hm"
        case .hours12: seconds ? "hmsa" : "hma"
        }
        if let timeTemplate, let timePattern = DateFormatter.dateFormat(fromTemplate: timeTemplate, options: 0, locale: locale) {
            parts.append(timePattern)
        }

        // The calendar week reads as a prefix: "KW 48 · So. 13:05".
        if calendarWeek, parts.count > 1 {
            return parts[0] + " · " + parts.dropFirst().joined(separator: " ")
        }
        return parts.isEmpty ? "HH:mm" : parts.joined(separator: " ")
    }

    /// Every meaningful combination (seconds only with a visible time).
    static func allCombinations(includingSeconds: Bool) -> [FormatOptions] {
        var result: [FormatOptions] = []
        for date in DateStyle.allCases {
            for weekday in WeekdayStyle.allCases {
                for calendarWeek in [false, true] {
                    for time in TimeStyle.allCases {
                        let secondsChoices = (includingSeconds && time != .off) ? [false, true] : [false]
                        for seconds in secondsChoices {
                            let options = FormatOptions(date: date, weekday: weekday, calendarWeek: calendarWeek, time: time, seconds: seconds)
                            if options.date == .off, options.weekday == .off, !options.calendarWeek, options.time == .off { continue }
                            result.append(options)
                        }
                    }
                }
            }
        }
        return result
    }

    /// The options that produce exactly `pattern`, or nil for a hand-written format.
    static func matching(_ pattern: String, locale: Locale = FormatOptions.appLocale, calendarWeekLabel: String, includingSeconds: Bool) -> FormatOptions? {
        allCombinations(includingSeconds: includingSeconds).first {
            $0.pattern(locale: locale, calendarWeekLabel: calendarWeekLabel) == pattern
        }
    }
}
