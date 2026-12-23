import AppKit
import Testing
import Foundation
import SwiftUI
@testable import Clock

struct ClockTests {

    private func freshDefaults() -> UserDefaults {
        let name = "ClockTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    @Test func worldClockRoundtrip() throws {
        let clock = WorldClock(label: "Tokyo", timeZoneIdentifier: "Asia/Tokyo")
        let data = try JSONEncoder().encode(clock)
        let decoded = try JSONDecoder().decode(WorldClock.self, from: data)
        #expect(decoded.id == clock.id)
        #expect(decoded.label == "Tokyo")
        #expect(decoded.timeZoneIdentifier == "Asia/Tokyo")
        #expect(decoded.timeZone == TimeZone(identifier: "Asia/Tokyo"))
    }

    @Test func worldClockInvalidTimeZone() {
        let clock = WorldClock(label: "Nowhere", timeZoneIdentifier: "Invalid/Zone")
        #expect(clock.timeZone == nil)
    }

    @Test func appStateDefaultFormats() {
        let state = AppState(defaults: freshDefaults())
        #expect(state.menuBarFormat == "HH:mm")
        #expect(state.worldClockFormat == "HH:mm")
        #expect(state.worldClocks.isEmpty)
    }

    @Test func appStateMenuBarText() {
        let state = AppState(defaults: freshDefaults())
        state.menuBarFormat = "HH:mm"
        let text = state.menuBarText
        #expect(!text.isEmpty)
    }

    @Test func appStateAddRemoveClocks() {
        let state = AppState(defaults: freshDefaults())
        state.addWorldClock(label: "London", timeZoneIdentifier: "Europe/London")
        #expect(state.worldClocks.count == 1)
        #expect(state.worldClocks[0].label == "London")

        state.addWorldClock(label: "Tokyo", timeZoneIdentifier: "Asia/Tokyo")
        #expect(state.worldClocks.count == 2)

        state.removeWorldClock(state.worldClocks[0].id)
        #expect(state.worldClocks.count == 1)
        #expect(state.worldClocks[0].label == "Tokyo")
    }

    /// A row can outlive its clock for a moment; its binding must stay usable.
    @Test func clockBindingSurvivesDeletionAndReordering() {
        let state = AppState(defaults: freshDefaults())
        state.addWorldClock(label: "London", timeZoneIdentifier: "Europe/London")
        state.addWorldClock(label: "Tokyo", timeZoneIdentifier: "Asia/Tokyo")
        let london = state.binding(for: state.worldClocks[0])
        let tokyo = state.binding(for: state.worldClocks[1])

        state.moveWorldClocks(from: IndexSet(integer: 1), to: 0)
        tokyo.wrappedValue.label = "Tōkyō"
        #expect(state.worldClocks.map(\.label) == ["Tōkyō", "London"])

        state.removeWorldClock(london.wrappedValue.id)
        #expect(london.wrappedValue.label == "London")
        london.wrappedValue.label = "Gone"
        #expect(state.worldClocks.map(\.label) == ["Tōkyō"])

        state.removeWorldClock(tokyo.wrappedValue.id)
        #expect(state.worldClocks.isEmpty)
        #expect(tokyo.wrappedValue.timeZoneIdentifier == "Asia/Tokyo")
    }

    @Test func appStateMoveClocks() {
        let state = AppState(defaults: freshDefaults())
        state.addWorldClock(label: "A", timeZoneIdentifier: "Europe/London")
        state.addWorldClock(label: "B", timeZoneIdentifier: "Asia/Tokyo")
        state.addWorldClock(label: "C", timeZoneIdentifier: "America/New_York")

        state.moveWorldClocks(from: IndexSet(integer: 0), to: 3)
        #expect(state.worldClocks[0].label == "B")
        #expect(state.worldClocks[2].label == "A")
    }

    // MARK: - WorldClock: resolvedCountryCode

    @Test func worldClockResolvedCountryCodeExplicit() {
        let clock = WorldClock(label: "Tokyo", timeZoneIdentifier: "Asia/Tokyo", countryCode: "JP")
        #expect(clock.resolvedCountryCode == "JP")
    }

    @Test func worldClockResolvedCountryCodeFromZoneTab() {
        let clock = WorldClock(label: "Tokyo", timeZoneIdentifier: "Asia/Tokyo")
        #expect(clock.resolvedCountryCode == "JP")
    }

    @Test func worldClockResolvedCountryCodeInvalidZone() {
        let clock = WorldClock(label: "Nowhere", timeZoneIdentifier: "Invalid/Zone")
        #expect(clock.resolvedCountryCode == nil)
    }

    // MARK: - WorldClock: flagEmoji

    @Test func worldClockFlagEmojiJapan() {
        let clock = WorldClock(label: "Tokyo", timeZoneIdentifier: "Asia/Tokyo", countryCode: "JP")
        #expect(clock.flagEmoji == "🇯🇵")
    }

    @Test func worldClockFlagEmojiUSA() {
        let clock = WorldClock(label: "New York", timeZoneIdentifier: "America/New_York", countryCode: "US")
        #expect(clock.flagEmoji == "🇺🇸")
    }

    @Test func worldClockFlagEmojiNilForInvalidZone() {
        let clock = WorldClock(label: "Nowhere", timeZoneIdentifier: "Invalid/Zone")
        #expect(clock.flagEmoji == nil)
    }

    // MARK: - WorldClock: showInMenuBar default

    @Test func worldClockShowInMenuBarDefaultsFalse() {
        let clock = WorldClock(label: "Tokyo", timeZoneIdentifier: "Asia/Tokyo")
        #expect(clock.showInMenuBar == false)
    }

    // MARK: - AppState: menuBarText with world clocks

    @Test func appStateMenuBarTextIncludesWorldClocks() {
        let state = AppState(defaults: freshDefaults())
        state.menuBarFormat = "HH:mm"
        state.worldClockFormat = "HH:mm"
        state.addWorldClock(label: "Tokyo", timeZoneIdentifier: "Asia/Tokyo")
        state.worldClocks[0].showInMenuBar = true

        let text = state.menuBarText
        #expect(text.contains("Tokyo"))
        #expect(text.contains("|"))
    }

    @Test func appStateMenuBarTextExcludesHiddenClocks() {
        let state = AppState(defaults: freshDefaults())
        state.addWorldClock(label: "Tokyo", timeZoneIdentifier: "Asia/Tokyo")
        // showInMenuBar defaults to false
        let text = state.menuBarText
        #expect(!text.contains("Tokyo"))
    }

    // MARK: - AppState: persistence

    @Test func appStatePersistsWorldClocks() {
        let defaults = freshDefaults()
        let state = AppState(defaults: defaults)
        state.addWorldClock(label: "Berlin", timeZoneIdentifier: "Europe/Berlin")

        let state2 = AppState(defaults: defaults)
        #expect(state2.worldClocks.count == 1)
        #expect(state2.worldClocks[0].label == "Berlin")
        #expect(state2.worldClocks[0].timeZoneIdentifier == "Europe/Berlin")
    }

    @Test func appStatePersistsFormats() {
        let defaults = freshDefaults()
        let state = AppState(defaults: defaults)
        state.menuBarFormat = "HH:mm:ss"
        state.worldClockFormat = "h:mm a"

        let state2 = AppState(defaults: defaults)
        #expect(state2.menuBarFormat == "HH:mm:ss")
        #expect(state2.worldClockFormat == "h:mm a")
    }

    // MARK: - AppState: worldClocksFirst

    @Test func appStateWorldClocksAfterLocalByDefault() {
        let state = AppState(defaults: freshDefaults())
        state.menuBarFormat = "HH:mm"
        state.worldClockFormat = "HH:mm"
        state.addWorldClock(label: "Tokyo", timeZoneIdentifier: "Asia/Tokyo")
        state.worldClocks[0].showInMenuBar = true

        let text = state.menuBarText
        let localRange = text.startIndex
        let tokyoRange = text.range(of: "Tokyo")!
        #expect(localRange < tokyoRange.lowerBound)
    }

    @Test func appStateWorldClocksBeforeLocalWhenEnabled() {
        let state = AppState(defaults: freshDefaults())
        state.menuBarFormat = "HH:mm"
        state.worldClockFormat = "HH:mm"
        state.worldClocksFirst = true
        state.addWorldClock(label: "Tokyo", timeZoneIdentifier: "Asia/Tokyo")
        state.worldClocks[0].showInMenuBar = true

        let text = state.menuBarText
        let tokyoRange = text.range(of: "Tokyo")!
        // The local time is the last segment after the final " | "
        let lastSeparator = text.range(of: " | ", options: .backwards)!
        #expect(tokyoRange.lowerBound < lastSeparator.lowerBound)
    }

    @Test func appStatePersistsWorldClocksFirst() {
        let defaults = freshDefaults()
        let state = AppState(defaults: defaults)
        state.worldClocksFirst = true

        let state2 = AppState(defaults: defaults)
        #expect(state2.worldClocksFirst == true)
    }

    // MARK: - AppState: showSeconds

    @Test func appStateShowSecondsDefaultsFalse() {
        let state = AppState(defaults: freshDefaults())
        #expect(state.showSeconds == false)
    }

    @Test func appStatePersistsShowSeconds() {
        let defaults = freshDefaults()
        let state = AppState(defaults: defaults)
        state.showSeconds = true

        let state2 = AppState(defaults: defaults)
        #expect(state2.showSeconds == true)
    }

    @Test func appStateMenuBarTextInsertsSecondsWhenEnabled() {
        let state = AppState(defaults: freshDefaults())
        state.menuBarFormat = "HH:mm"
        state.currentDate = Calendar.current.date(
            from: DateComponents(year: 2026, month: 1, day: 15, hour: 14, minute: 23, second: 7))!

        #expect(state.menuBarText == "14:23")
        state.showSeconds = true
        #expect(state.menuBarText == "14:23:07")
    }

    @Test func appStateMenuBarTextSecondsOnlyAffectsLocalTime() {
        let state = AppState(defaults: freshDefaults())
        state.menuBarFormat = "HH:mm"
        state.worldClockFormat = "HH:mm"
        state.showSeconds = true
        state.addWorldClock(label: "Tokyo", timeZoneIdentifier: "Asia/Tokyo")
        state.worldClocks[0].showInMenuBar = true

        // The world clock segment keeps the minute-only world clock format.
        let text = state.menuBarText
        let tokyoSegment = text.components(separatedBy: " | ").first { $0.contains("Tokyo") }
        #expect(tokyoSegment != nil)
        #expect(tokyoSegment?.filter { $0 == ":" }.count == 1)
    }

    // MARK: - String: insertingSeconds

    @Test func insertingSecondsDisabledReturnsUnchanged() {
        #expect("HH:mm".insertingSeconds(false) == "HH:mm")
    }

    @Test func insertingSecondsAddsAfterMinutes() {
        #expect("HH:mm".insertingSeconds(true) == "HH:mm:ss")
    }

    @Test func insertingSecondsPreservesTrailingTokens() {
        #expect("h:mm a".insertingSeconds(true) == "h:mm:ss a")
        #expect("EEE HH:mm".insertingSeconds(true) == "EEE HH:mm:ss")
    }

    @Test func insertingSecondsReusesDotSeparator() {
        #expect("HH.mm".insertingSeconds(true) == "HH.mm.ss")
    }

    @Test func insertingSecondsNoOpWhenAlreadyPresent() {
        #expect("HH:mm:ss".insertingSeconds(true) == "HH:mm:ss")
    }

    @Test func insertingSecondsNoOpWhenNoMinuteField() {
        #expect("EEEE, d MMMM".insertingSeconds(true) == "EEEE, d MMMM")
    }

    // MARK: - HolidayService: countryCode

    @Test func holidayServiceCountryCodeForKnownZone() {
        #expect(HolidayService.countryCode(for: "Asia/Tokyo") == "JP")
        #expect(HolidayService.countryCode(for: "Europe/Berlin") == "DE")
        #expect(HolidayService.countryCode(for: "America/New_York") == "US")
    }

    @Test func holidayServiceCountryCodeForUnknownZone() {
        #expect(HolidayService.countryCode(for: "Invalid/Zone") == nil)
    }

    // MARK: - HolidayService: resolveCountryCode

    @Test func holidayServiceResolveCountryCodePrefersExplicit() {
        let service = HolidayService()
        let clock = WorldClock(label: "Tokyo", timeZoneIdentifier: "Asia/Tokyo", countryCode: "DE")
        #expect(service.resolveCountryCode(for: clock) == "DE")
    }

    @Test func holidayServiceResolveCountryCodeFallsBackToZoneTab() {
        let service = HolidayService()
        let clock = WorldClock(label: "Tokyo", timeZoneIdentifier: "Asia/Tokyo")
        #expect(service.resolveCountryCode(for: clock) == "JP")
    }

    // MARK: - HolidayService: nextHoliday

    @Test func holidayServiceNextHolidayReturnsNilWhenEmpty() {
        let service = HolidayService()
        let clock = WorldClock(label: "Tokyo", timeZoneIdentifier: "Asia/Tokyo")
        #expect(service.nextHoliday(for: clock) == nil)
    }

    @Test func holidayServiceNextHolidayReturnsStoredHoliday() {
        let service = HolidayService()
        let holiday = PublicHoliday(date: "2026-01-01", localName: "元日", name: "New Year's Day", countryCode: "JP")
        service.store([holiday], forCountry: "JP")

        let clock = WorldClock(label: "Tokyo", timeZoneIdentifier: "Asia/Tokyo")
        let result = service.nextHoliday(for: clock, on: day(2025, 12, 30))
        #expect(result?.name == "New Year's Day")
        #expect(result?.localName == "元日")
    }

    // MARK: - MenuBarPanel: parseTime

    @Test func parseTime24Hour() {
        let ref = makeDate(hour: 12, minute: 0)
        let result = MenuBarPanel.parseTime("15:30", relativeTo: ref)
        #expect(result != nil)
        let comps = Calendar.current.dateComponents([.hour, .minute], from: result!)
        #expect(comps.hour == 15)
        #expect(comps.minute == 30)
    }

    @Test func parseTimeSingleDigitHour() {
        let ref = makeDate(hour: 12, minute: 0)
        let result = MenuBarPanel.parseTime("9:05", relativeTo: ref)
        #expect(result != nil)
        let comps = Calendar.current.dateComponents([.hour, .minute], from: result!)
        #expect(comps.hour == 9)
        #expect(comps.minute == 5)
    }

    @Test func parseTimeDotSeparator() {
        let ref = makeDate(hour: 12, minute: 0)
        let result = MenuBarPanel.parseTime("14.45", relativeTo: ref)
        #expect(result != nil)
        let comps = Calendar.current.dateComponents([.hour, .minute], from: result!)
        #expect(comps.hour == 14)
        #expect(comps.minute == 45)
    }

    @Test func parseTimeBareNumber() {
        let ref = makeDate(hour: 12, minute: 0)
        let result = MenuBarPanel.parseTime("9", relativeTo: ref)
        #expect(result != nil)
        let comps = Calendar.current.dateComponents([.hour, .minute], from: result!)
        #expect(comps.hour == 9)
        #expect(comps.minute == 0)
    }

    @Test func parseTimeBareNumberBoundary() {
        let ref = makeDate(hour: 12, minute: 0)
        #expect(MenuBarPanel.parseTime("0", relativeTo: ref) != nil)
        #expect(MenuBarPanel.parseTime("23", relativeTo: ref) != nil)
        #expect(MenuBarPanel.parseTime("24", relativeTo: ref) == nil)
        #expect(MenuBarPanel.parseTime("-1", relativeTo: ref) == nil)
    }

    @Test func parseTimeInvalidInput() {
        let ref = makeDate(hour: 12, minute: 0)
        #expect(MenuBarPanel.parseTime("abc", relativeTo: ref) == nil)
    }

    @Test func parseTimeCompactFormat() {
        let ref = makeDate(hour: 12, minute: 0)
        let result = MenuBarPanel.parseTime("1430", relativeTo: ref)
        #expect(result != nil)
        let comps = Calendar.current.dateComponents([.hour, .minute], from: result!)
        #expect(comps.hour == 14)
        #expect(comps.minute == 30)
    }

    // MARK: - FormatToken: parsing and serialization

    @Test func formatTokenParseSimpleTime() {
        let tokens = FormatToken.parse("HH:mm")
        #expect(tokens.map(\.kind) == [.hours24, .colon, .minutes])
    }

    @Test func formatTokenParseWithWeekday() {
        let tokens = FormatToken.parse("EEE HH:mm")
        #expect(tokens.map(\.kind) == [.weekdayShort, .space, .hours24, .colon, .minutes])
    }

    @Test func formatTokenParseCalendarWeek() {
        let tokens = FormatToken.parse("'W'w · EEE HH:mm")
        #expect(tokens.map(\.kind) == [.calendarWeek, .middleDot, .weekdayShort, .space, .hours24, .colon, .minutes])
    }

    @Test func formatTokenParseISODate() {
        let tokens = FormatToken.parse("yyyy-MM-dd HH:mm")
        #expect(tokens.map(\.kind) == [.yearFull, .dash, .monthNumeric, .dash, .dayPadded, .space, .hours24, .colon, .minutes])
    }

    @Test func formatTokenParseFullDate() {
        let tokens = FormatToken.parse("EEEE, d MMMM")
        #expect(tokens.map(\.kind) == [.weekdayFull, .comma, .space, .dayOfMonth, .space, .monthFull])
    }

    @Test func formatTokenParse12Hour() {
        let tokens = FormatToken.parse("h:mm a")
        #expect(tokens.map(\.kind) == [.hours12, .colon, .minutes, .space, .ampm])
    }

    @Test func formatTokenParseSeconds() {
        let tokens = FormatToken.parse("HH:mm:ss")
        #expect(tokens.map(\.kind) == [.hours24, .colon, .minutes, .colon, .seconds])
    }

    @Test func formatTokenParseDateWithMonth() {
        let tokens = FormatToken.parse("dd MMM HH:mm")
        #expect(tokens.map(\.kind) == [.dayPadded, .space, .monthShort, .space, .hours24, .colon, .minutes])
    }

    @Test func formatTokenRoundTripAllPresets() {
        let presets = [
            "HH:mm", "h:mm a", "HH:mm:ss", "EEE HH:mm",
            "'W'w · EEE HH:mm", "dd MMM HH:mm", "yyyy-MM-dd HH:mm", "EEEE, d MMMM",
        ]
        for preset in presets {
            let tokens = FormatToken.parse(preset)
            let roundTripped = FormatToken.icuString(from: tokens)
            #expect(roundTripped == preset, "Round-trip failed for: \(preset) → \(roundTripped)")
        }
    }

    @Test func formatTokenEmptyString() {
        let tokens = FormatToken.parse("")
        #expect(tokens.isEmpty)
        #expect(FormatToken.icuString(from: []) == "")
    }

    @Test func formatTokenSerializeFromKinds() {
        let tokens = [FormatToken(kind: .hours24), FormatToken(kind: .colon), FormatToken(kind: .minutes)]
        #expect(FormatToken.icuString(from: tokens) == "HH:mm")
    }

    // MARK: - WorldClock: teamSize

    @Test func worldClockTeamSizeDefaultsToOne() {
        let clock = WorldClock(label: "Munich", timeZoneIdentifier: "Europe/Berlin")
        #expect(clock.teamSize == 1)
    }

    @Test func worldClockTeamSizeRoundtrip() throws {
        let clock = WorldClock(label: "Bangalore", timeZoneIdentifier: "Asia/Kolkata", teamSize: 4)
        let data = try JSONEncoder().encode(clock)
        let decoded = try JSONDecoder().decode(WorldClock.self, from: data)
        #expect(decoded.teamSize == 4)
    }

    @Test func worldClockDecodesLegacyJSONWithoutTeamSize() throws {
        // Legacy persisted clocks (pre-teamSize) should decode with teamSize == 1.
        let json = """
        {
          "id": "550E8400-E29B-41D4-A716-446655440000",
          "label": "Lisbon",
          "timeZoneIdentifier": "Europe/Lisbon",
          "showInMenuBar": false
        }
        """.data(using: .utf8)!
        let decoded = try JSONDecoder().decode(WorldClock.self, from: json)
        #expect(decoded.label == "Lisbon")
        #expect(decoded.teamSize == 1)
    }

    // MARK: - Sprint: workdays

    @Test func sprintWorkdaysExcludeWeekends() {
        let calendar = Sprint.mondayCalendar
        // Monday Jan 5, 2026 → Friday Jan 16, 2026 (two weeks)
        let start = calendar.date(from: DateComponents(year: 2026, month: 1, day: 5))!
        let end = calendar.date(from: DateComponents(year: 2026, month: 1, day: 16))!
        let sprint = Sprint(name: nil, startDate: start, endDate: end, isCustom: false)
        let days = sprint.workdays(calendar: calendar)
        #expect(days.count == 10)
        for day in days {
            let weekday = calendar.component(.weekday, from: day)
            #expect(weekday != 1 && weekday != 7, "Sat/Sun should be excluded")
        }
    }

    @Test func sprintContainsDate() {
        let calendar = Sprint.mondayCalendar
        let start = calendar.date(from: DateComponents(year: 2026, month: 3, day: 2))!
        let end = calendar.date(from: DateComponents(year: 2026, month: 3, day: 13))!
        let sprint = Sprint(name: nil, startDate: start, endDate: end, isCustom: false)
        let inside = calendar.date(from: DateComponents(year: 2026, month: 3, day: 8))!
        let before = calendar.date(from: DateComponents(year: 2026, month: 3, day: 1))!
        let after = calendar.date(from: DateComponents(year: 2026, month: 3, day: 14))!
        #expect(sprint.contains(inside, calendar: calendar))
        #expect(!sprint.contains(before, calendar: calendar))
        #expect(!sprint.contains(after, calendar: calendar))
    }

    // MARK: - AppState: sprint resolution

    @Test func sprintCadenceContainsToday() {
        let state = AppState(defaults: freshDefaults())
        let calendar = Sprint.mondayCalendar
        let start = calendar.date(from: DateComponents(year: 2026, month: 1, day: 5))! // Monday
        state.sprintCadenceStart = start
        state.sprintCadenceLengthWeeks = 2

        let date = calendar.date(from: DateComponents(year: 2026, month: 1, day: 12))!
        let sprint = state.sprint(at: date)
        #expect(sprint.contains(date, calendar: calendar))
        #expect(sprint.isCustom == false)
    }

    @Test func sprintCadenceAutoRollsForward() {
        let state = AppState(defaults: freshDefaults())
        let calendar = Sprint.mondayCalendar
        let start = calendar.date(from: DateComponents(year: 2026, month: 1, day: 5))!
        state.sprintCadenceStart = start
        state.sprintCadenceLengthWeeks = 2

        // 5 weeks past start → second iteration after the base (Feb 2 - Feb 15)
        let date = calendar.date(from: DateComponents(year: 2026, month: 2, day: 9))!
        let sprint = state.sprint(at: date)
        let expectedStart = calendar.date(from: DateComponents(year: 2026, month: 2, day: 2))!
        #expect(calendar.startOfDay(for: sprint.startDate) == calendar.startOfDay(for: expectedStart))
    }

    @Test func sprintCustomOverridesCadence() {
        let state = AppState(defaults: freshDefaults())
        let calendar = Sprint.mondayCalendar
        let cadenceStart = calendar.date(from: DateComponents(year: 2026, month: 1, day: 5))!
        state.sprintCadenceStart = cadenceStart
        state.sprintCadenceLengthWeeks = 2

        let customStart = calendar.date(from: DateComponents(year: 2026, month: 12, day: 18))!
        let customEnd = calendar.date(from: DateComponents(year: 2027, month: 1, day: 5))!
        let custom = Sprint(name: "Christmas", startDate: customStart, endDate: customEnd, isCustom: true)
        state.customSprints = [custom]

        let inside = calendar.date(from: DateComponents(year: 2026, month: 12, day: 28))!
        let resolved = state.sprint(at: inside)
        #expect(resolved.isCustom)
        #expect(resolved.name == "Christmas")
    }

    private func day(_ year: Int, _ month: Int, _ day: Int) -> Date {
        Sprint.mondayCalendar.date(from: DateComponents(year: year, month: month, day: day))!
    }

    /// Two-week sprints from Mon Dec 21, 2026, with teams in London (4) and Tokyo (2).
    private func sprintState() -> AppState {
        let state = AppState(defaults: freshDefaults())
        state.sprintCadenceStart = day(2026, 12, 21)
        state.sprintCadenceLengthWeeks = 2
        state.worldClocks = [
            WorldClock(label: "London", timeZoneIdentifier: "Europe/London", teamSize: 4),
            WorldClock(label: "Tokyo", timeZoneIdentifier: "Asia/Tokyo", teamSize: 2),
            WorldClock(label: "Lisbon", timeZoneIdentifier: "Europe/Lisbon", teamSize: 0),
        ]
        state.holidayService.store([
            PublicHoliday(date: "2026-12-25", localName: "Christmas Day", name: "Christmas Day", countryCode: "GB"),
            PublicHoliday(date: "2027-01-01", localName: "New Year's Day", name: "New Year's Day", countryCode: "GB"),
        ], forCountry: "GB")
        state.holidayService.store([
            PublicHoliday(date: "2027-01-01", localName: "元日", name: "New Year's Day", countryCode: "JP"),
        ], forCountry: "JP")
        return state
    }

    @Test func sprintBeforeCadenceStartIsFound() {
        let sprint = sprintState().sprint(at: day(2026, 12, 20))
        #expect(sprint.startDate == day(2026, 12, 7))
        #expect(sprint.endDate == day(2026, 12, 20))
    }

    @Test func sprintNavigationStepsForwardAndBack() {
        let state = sprintState()
        let current = state.sprint(at: day(2026, 12, 23))
        #expect(state.sprint(after: current, forward: true).startDate == day(2027, 1, 4))
        #expect(state.sprint(after: current, forward: false).startDate == day(2026, 12, 7))
    }

    @Test func customSprintCutsRegularSprintsShort() {
        let state = sprintState()
        state.addCustomSprint(name: "Kickoff", from: day(2027, 1, 6), to: day(2027, 1, 8))

        // Every day belongs to exactly one sprint: before, custom, after.
        let before = state.sprint(at: day(2027, 1, 4))
        #expect(before.startDate == day(2027, 1, 4))
        #expect(before.endDate == day(2027, 1, 5))
        #expect(state.sprint(at: day(2027, 1, 7)).name == "Kickoff")
        let after = state.sprint(at: day(2027, 1, 12))
        #expect(after.startDate == day(2027, 1, 9))
        #expect(after.endDate == day(2027, 1, 17))

        #expect(state.sprint(after: before, forward: true).isCustom)
    }

    @Test func navigationSkipsLeftoverWeekends() {
        let state = sprintState()
        // Leaves only Sat/Sun Jan 16–17 of the regular sprint.
        let custom = state.addCustomSprint(from: day(2027, 1, 4), to: day(2027, 1, 15))
        #expect(state.sprint(after: custom, forward: true).startDate == day(2027, 1, 18))
    }

    @Test func newCustomSprintReplacesOverlappingOnes() {
        let state = sprintState()
        state.addCustomSprint(name: "A", from: day(2027, 1, 4), to: day(2027, 1, 8))
        state.addCustomSprint(name: "B", from: day(2027, 1, 11), to: day(2027, 1, 15))
        #expect(state.customSprints(overlapping: day(2027, 1, 8), day(2027, 1, 9)).map(\.name) == ["A"])
        state.addCustomSprint(name: "  C ", from: day(2027, 1, 7), to: day(2027, 1, 9))
        #expect(state.customSprints.map(\.name) == ["C", "B"])
    }

    @Test func changingLengthKeepsTheSprintsStart() {
        let state = sprintState()
        state.setSprintLength(weeks: 3, keepingStartAt: day(2027, 1, 13)) // sprint from Jan 4
        let sprint = state.sprint(at: day(2027, 1, 13))
        #expect(sprint.startDate == day(2027, 1, 4))
        #expect(sprint.endDate == day(2027, 1, 24))
    }

    // MARK: - AppState: capacity and days off

    @Test func capacityCountsHolidaysPerTeam() {
        let state = sprintState()
        let capacity = state.capacity(of: state.sprint(at: day(2026, 12, 23)))
        #expect(capacity.days.count == 10)
        #expect(capacity.total == 60)
        #expect(capacity.lost == 4 + 6) // Dec 25: London; Jan 1: both
        #expect(capacity.available == 50)
        #expect(capacity.present(on: day(2026, 12, 25)) == 2)
        #expect(capacity.present(on: day(2027, 1, 1)) == 0)
        #expect(capacity.present(on: day(2026, 12, 28)) == 6)
    }

    @Test func toggledDaysOffChangeCapacityAndPersist() {
        let defaults = freshDefaults()
        let state = AppState(defaults: defaults)
        state.sprintCadenceStart = day(2026, 12, 21)
        state.worldClocks = [WorldClock(label: "London", timeZoneIdentifier: "Europe/London", teamSize: 4)]
        state.holidayService.store([
            PublicHoliday(date: "2026-12-25", localName: "Christmas Day", name: "Christmas Day", countryCode: "GB"),
        ], forCountry: "GB")
        let sprint = state.sprint(at: day(2026, 12, 23))
        func london() -> WorldClock { state.worldClocks[0] }

        // A bridge day, and working on the holiday
        state.toggleDayOff(for: london(), on: day(2026, 12, 24))
        #expect(state.dayOffReason(for: london(), on: day(2026, 12, 24)) != nil)
        #expect(state.capacity(of: sprint).lost == 8)
        state.toggleDayOff(for: london(), on: day(2026, 12, 25))
        #expect(state.dayOffReason(for: london(), on: day(2026, 12, 25)) == nil)
        #expect(state.capacity(of: sprint).lost == 4)

        let restored = AppState(defaults: defaults).worldClocks[0]
        #expect(restored.dayOverrides == ["2026-12-24": true, "2026-12-25": false])

        // Toggling back leaves nothing behind
        state.toggleDayOff(for: london(), on: day(2026, 12, 24))
        state.toggleDayOff(for: london(), on: day(2026, 12, 25))
        #expect(london().dayOverrides.isEmpty)
        #expect(state.dayOffReason(for: london(), on: day(2026, 12, 25)) == "Christmas Day")
    }

    @Test func teamSizeStaysInRange() {
        let state = sprintState()
        state.setTeamSize(-1, for: state.worldClocks[0])
        #expect(state.worldClocks[0].teamSize == 0)
        #expect(state.teams.map(\.label) == ["Tokyo"])
        state.setTeamSize(150, for: state.worldClocks[0])
        #expect(state.worldClocks[0].teamSize == 99)
    }

    // MARK: - PanelModel

    @Test func panelShowsSixWeeksFromMonday() {
        let panel = PanelModel(today: day(2026, 12, 23))
        #expect(panel.weeks.count == 6)
        #expect(panel.weeks[0].first == day(2026, 11, 30))
        #expect(panel.weeks[5].last == day(2027, 1, 10))
    }

    @Test func panelStepsByMode() {
        let state = sprintState()
        let panel = PanelModel(today: day(2026, 12, 23))

        panel.step(forward: true, mode: .month, state: state)
        #expect(panel.displayedMonth == day(2027, 1, 1))
        #expect(panel.selectedDay == day(2026, 12, 23)) // browsing doesn't change the selection

        panel.step(forward: true, mode: .sprint, state: state)
        #expect(panel.selectedDay == day(2027, 1, 4))
        panel.step(forward: false, mode: .day, state: state)
        #expect(panel.selectedDay == day(2027, 1, 3))

        panel.goToToday(day(2026, 12, 23))
        #expect(panel.displayedMonth == day(2026, 12, 1))
    }

    @Test func panelTimeFollowsNowUntilOneIsChosen() {
        let calendar = Calendar.current
        let now = calendar.date(bySettingHour: 12, minute: 4, second: 30, of: day(2026, 12, 23))!
        let panel = PanelModel(today: day(2026, 12, 23))
        #expect(panel.moment(now: now) == now)

        panel.timeInput = "15:30"
        #expect(panel.minute == 15 * 60 + 30)
        panel.timeInput = "abc"
        #expect(panel.minute == nil)

        panel.select(day(2026, 12, 25))
        #expect(panel.moment(now: now) == calendar.date(bySettingHour: 12, minute: 4, second: 0, of: day(2026, 12, 25)))
    }

    @Test func panelModePersists() {
        let defaults = freshDefaults()
        let state = AppState(defaults: defaults)
        #expect(state.panelMode == .month)
        state.panelMode = .day
        #expect(AppState(defaults: defaults).panelMode == .day)
    }

    // MARK: - DayTimeline

    @Test func timelineSegmentsCoverTheDay() {
        for offset in [0, -360, 480, 330, 765] {
            let segments = DayTimeline.segments(offset: offset)
            #expect(segments.first?.start == 0)
            #expect(segments.last?.end == 1440)
            #expect(zip(segments, segments.dropFirst()).allSatisfy { $0.end == $1.start })
            let work = segments.filter { $0.phase == .work }.reduce(0) { $0 + $1.end - $1.start }
            #expect(work == 8 * 60)
        }
        // Delhi (+4:30 from Berlin) starts work at 4:30 here
        #expect(DayTimeline.segments(offset: 270).first { $0.phase == .work }?.start == 270)
    }

    @Test func sharedWorkHoursFindsOverlaps() {
        let berlin = DayTimeline.Place(name: "Berlin", offset: 0)
        let london = DayTimeline.Place(name: "London", offset: -60)
        let newYork = DayTimeline.Place(name: "New York", offset: -360)
        let tokyo = DayTimeline.Place(name: "Tokyo", offset: 480)

        #expect(DayTimeline.sharedWorkHours([berlin, tokyo]).isEmpty)
        #expect(DayTimeline.sharedWorkHours([berlin, newYork, tokyo]) == [.init(names: ["Berlin", "New York"], start: 900, end: 1020)])

        let three = DayTimeline.sharedWorkHours([berlin, london, newYork])
        #expect(three.first == .init(names: ["Berlin", "London", "New York"], start: 900, end: 1020))
        // Smaller groups count the whole time they share, not only the part without the others.
        #expect(three.contains(.init(names: ["London", "New York"], start: 900, end: 1080)))
    }

    @Test func sharedWorkHoursContinuePastMidnight() {
        // Two places that work from 20:00 to 4:00 local time
        let places = [DayTimeline.Place(name: "A", offset: -660), DayTimeline.Place(name: "B", offset: -660)]
        #expect(DayTimeline.sharedWorkHours(places) == [.init(names: ["A", "B"], start: 1200, end: 1680)])
    }

    // MARK: - HolidayService: regional holidays

    /// Excerpt of the Nager.Date response for GB, November 2026 onwards.
    private func ukHolidays() -> [PublicHoliday] {
        [
            PublicHoliday(date: "2026-11-30", localName: "Saint Andrew's Day", name: "Saint Andrew's Day", countryCode: "GB", global: false, counties: ["GB-SCT"]),
            PublicHoliday(date: "2026-12-25", localName: "Christmas Day", name: "Christmas Day", countryCode: "GB", global: true, counties: nil),
            PublicHoliday(date: "2027-01-01", localName: "New Year's Day", name: "New Year's Day", countryCode: "GB", global: false, counties: ["GB-ENG", "GB-NIR", "GB-SCT", "GB-WLS"]),
            PublicHoliday(date: "2027-03-29", localName: "Easter Monday", name: "Easter Monday", countryCode: "GB", global: false, counties: ["GB-ENG", "GB-WLS", "GB-NIR"]),
        ]
    }

    @Test func publicHolidayDecodesRegionalFields() throws {
        let json = """
        {"date":"2026-11-30","localName":"Saint Andrew's Day","name":"Saint Andrew's Day","countryCode":"GB","fixed":false,"global":false,"counties":["GB-SCT"],"launchYear":null,"types":["Public"]}
        """.data(using: .utf8)!
        let holiday = try JSONDecoder().decode(PublicHoliday.self, from: json)
        #expect(holiday.global == false)
        #expect(holiday.counties == ["GB-SCT"])
    }

    @Test func publicHolidayWithoutRegionalFieldsCountsAsNationwide() throws {
        let json = """
        {"date":"2026-12-25","localName":"Christmas Day","name":"Christmas Day","countryCode":"GB"}
        """.data(using: .utf8)!
        let holiday = try JSONDecoder().decode(PublicHoliday.self, from: json)
        #expect(holiday.applies(toRegion: nil))
        #expect(holiday.applies(toRegion: "GB-SCT"))
    }

    @Test func publicHolidayAppliesOnlyInItsRegions() {
        let easterMonday = ukHolidays()[3]
        #expect(!easterMonday.applies(toRegion: nil))
        #expect(easterMonday.applies(toRegion: "GB-ENG"))
        #expect(!easterMonday.applies(toRegion: "GB-SCT"))
    }

    @Test func nextHolidaySkipsRegionalHolidaysWithoutRegion() {
        let service = HolidayService()
        service.store(ukHolidays(), forCountry: "GB")
        let london = WorldClock(label: "London", timeZoneIdentifier: "Europe/London")
        #expect(service.nextHoliday(for: london, on: day(2026, 11, 15))?.name == "Christmas Day")
    }

    @Test func nextHolidayIncludesHolidaysOfTheClocksRegion() {
        let service = HolidayService()
        service.store(ukHolidays(), forCountry: "GB")
        let edinburgh = WorldClock(label: "Edinburgh", timeZoneIdentifier: "Europe/London", region: "GB-SCT")
        #expect(service.nextHoliday(for: edinburgh, on: day(2026, 11, 15))?.name == "Saint Andrew's Day")
        let london = WorldClock(label: "London", timeZoneIdentifier: "Europe/London", region: "GB-ENG")
        #expect(service.nextHoliday(for: london, on: day(2026, 11, 15))?.name == "Christmas Day")
    }

    @Test func holidayOnDayRespectsRegion() {
        let service = HolidayService()
        service.store(ukHolidays(), forCountry: "GB")
        let noRegion = WorldClock(label: "London", timeZoneIdentifier: "Europe/London")
        let england = WorldClock(label: "London", timeZoneIdentifier: "Europe/London", region: "GB-ENG")

        #expect(service.holiday(for: noRegion, on: day(2026, 12, 25))?.name == "Christmas Day")
        #expect(service.holiday(for: noRegion, on: day(2027, 3, 29)) == nil)
        #expect(service.holiday(for: england, on: day(2027, 3, 29))?.name == "Easter Monday")
        #expect(service.holiday(for: england, on: day(2026, 12, 24)) == nil)
    }

    @Test func storingAnotherYearKeepsTheFirst() {
        let service = HolidayService()
        let clock = WorldClock(label: "London", timeZoneIdentifier: "Europe/London")
        func christmas(_ year: Int) -> PublicHoliday {
            PublicHoliday(date: "\(year)-12-25", localName: "Christmas Day", name: "Christmas Day", countryCode: "GB")
        }
        service.store([christmas(2027)], forCountry: "GB")
        service.store([christmas(2026)], forCountry: "gb")
        #expect(service.holiday(for: clock, on: day(2026, 12, 25)) != nil)
        #expect(service.holiday(for: clock, on: day(2027, 12, 25)) != nil)
        // Past holidays stay known, but aren't "next".
        #expect(service.nextHoliday(for: clock, on: day(2026, 12, 25))?.date == "2026-12-25")
        #expect(service.nextHoliday(for: clock, on: day(2026, 12, 26))?.date == "2027-12-25")
    }

    @Test func regionsListsSubdivisionsFromHolidayData() {
        let service = HolidayService()
        let london = WorldClock(label: "London", timeZoneIdentifier: "Europe/London")
        #expect(service.regions(for: london).isEmpty)
        service.store(ukHolidays(), forCountry: "GB")
        #expect(service.regions(for: london) == ["GB-ENG", "GB-NIR", "GB-SCT", "GB-WLS"])
    }

    @Test func worldClockRegionRoundtripsAndDefaultsToNil() throws {
        let clock = WorldClock(label: "Edinburgh", timeZoneIdentifier: "Europe/London", region: "GB-SCT")
        let decoded = try JSONDecoder().decode(WorldClock.self, from: try JSONEncoder().encode(clock))
        #expect(decoded.region == "GB-SCT")

        let legacy = """
        {"id":"\(UUID().uuidString)","label":"London","timeZoneIdentifier":"Europe/London","showInMenuBar":false,"teamSize":2}
        """.data(using: .utf8)!
        #expect(try JSONDecoder().decode(WorldClock.self, from: legacy).region == nil)
    }

    // MARK: - TimeCopyButton

    @Test func copyReplacesPasteboardContents() {
        let pasteboard = NSPasteboard.withUniqueName() // not the user's clipboard
        defer { pasteboard.releaseGlobally() }
        TimeCopyButton.copy("19:49", to: pasteboard)
        TimeCopyButton.copy("05:49", to: pasteboard)
        #expect(pasteboard.string(forType: .string) == "05:49")
        #expect(pasteboard.pasteboardItems?.count == 1)
    }

    // MARK: - AppUpdater

    @Test func updateModeMapsToSparkleSettings() {
        #expect(UpdateMode(checks: false, downloads: false) == .manual)
        #expect(UpdateMode(checks: false, downloads: true) == .manual)
        #expect(UpdateMode(checks: true, downloads: false) == .notify)
        #expect(UpdateMode(checks: true, downloads: true) == .automatic)
        for mode in UpdateMode.allCases {
            #expect(UpdateMode(checks: mode.checksAutomatically, downloads: mode.downloadsAutomatically) == mode)
        }
    }

    @Test func updateIsNoticedOnce() {
        // First launch ever: nothing to announce
        let fresh = freshDefaults()
        let updater = AppUpdater()
        updater.noteLaunch(of: "2.0.0", defaults: fresh)
        #expect(updater.updatedToVersion == nil)
        updater.noteLaunch(of: "2.0.0", defaults: fresh)
        #expect(updater.updatedToVersion == nil)
        updater.noteLaunch(of: "2.0.10", defaults: fresh)
        #expect(updater.updatedToVersion == "2.0.10")
        updater.dismissUpdateNote()
        #expect(updater.updatedToVersion == nil)
        updater.noteLaunch(of: "2.0.9", defaults: fresh) // going back isn't an update
        #expect(updater.updatedToVersion == nil)

        // Coming from a version that didn't record itself
        let existing = freshDefaults()
        existing.set("HH:mm", forKey: "menuBarFormat")
        updater.noteLaunch(of: "2.0.0", defaults: existing)
        #expect(updater.updatedToVersion == "2.0.0")
        #expect(AppUpdater.releaseNotesURL(for: "2.0.0").lastPathComponent == "v2.0.0")
    }

    @Test func updaterDoesNotRunInTests() {
        let updater = AppUpdater()
        updater.checkForUpdates()
        #expect(!updater.isRunning)
        #expect(updater.availableVersion == nil)
    }

    @Test func updateConfigurationIsInInfoPlist() throws {
        let info = try #require(Bundle.main.infoDictionary)
        let feed = try #require(URL(string: info["SUFeedURL"] as? String ?? ""))
        #expect(feed.scheme == "https")
        let key = try #require(Data(base64Encoded: info["SUPublicEDKey"] as? String ?? ""))
        #expect(key.count == 32)
        #expect(info["SUEnableInstallerLauncherService"] as? Bool == true)
        #expect(info["LSUIElement"] as? Bool == true) // generated keys survive the merge
    }

    // MARK: - LaunchAtLogin: first-launch question

    @Test func launchAtLoginAsksNewUsersOnly() {
        let path = "/Applications/Clock.app"
        #expect(LaunchAtLogin.shouldAsk(defaults: freshDefaults(), isEnabled: false, bundlePath: path))
        #expect(!LaunchAtLogin.shouldAsk(defaults: freshDefaults(), isEnabled: true, bundlePath: path))

        let existing = freshDefaults()
        existing.set("HH:mm", forKey: "menuBarFormat")
        #expect(!LaunchAtLogin.shouldAsk(defaults: existing, isEnabled: false, bundlePath: path))

        let asked = freshDefaults()
        asked.set(true, forKey: "launchAtLoginAsked")
        #expect(!LaunchAtLogin.shouldAsk(defaults: asked, isEnabled: false, bundlePath: path))
    }

    @Test func launchAtLoginDoesNotAskFromTemporaryLocations() {
        for path in ["/Volumes/Clock/Clock.app", "/private/var/folders/x/T/AppTranslocation/ABC/d/Clock.app"] {
            #expect(!LaunchAtLogin.shouldAsk(defaults: freshDefaults(), isEnabled: false, bundlePath: path))
        }
    }

    // MARK: - FormatOptions

    @MainActor @Test func formatOptionsDefaultIs24HourTime() {
        let de = Locale(identifier: "de_DE")
        #expect(FormatOptions.default.pattern(locale: de, calendarWeekLabel: "KW") == "HH:mm")
    }

    @MainActor @Test func formatOptionsGermanPatterns() {
        let de = Locale(identifier: "de_DE")
        var options = FormatOptions(date: .month, weekday: .short, calendarWeek: true, time: .hours24)
        #expect(options.pattern(locale: de, calendarWeekLabel: "KW") == "'KW' w · EEE d. MMM HH:mm")

        options = FormatOptions(date: .numeric, weekday: .off, time: .hours24, seconds: true)
        #expect(options.pattern(locale: de, calendarWeekLabel: "KW") == "d.M. HH:mm:ss")

        options = FormatOptions(date: .off, weekday: .full, time: .off)
        #expect(options.pattern(locale: de, calendarWeekLabel: "KW") == "EEEE")
    }

    @MainActor @Test func formatOptionsEnglishTwelveHour() {
        let en = Locale(identifier: "en_US")
        let options = FormatOptions(date: .off, weekday: .short, time: .hours12)
        // ICU puts a narrow no-break space (U+202F) before the AM/PM marker.
        #expect(options.pattern(locale: en, calendarWeekLabel: "CW") == "EEE h:mm\u{202F}a")
    }

    @MainActor @Test func formatOptionsCalendarWeekAloneHasNoSeparator() {
        let de = Locale(identifier: "de_DE")
        let options = FormatOptions(calendarWeek: true, time: .off)
        #expect(options.pattern(locale: de, calendarWeekLabel: "KW") == "'KW' w")
    }

    @MainActor @Test func formatOptionsEveryCombinationIsRecognized() {
        for identifier in ["de_DE", "en_US", "fr_FR"] {
            let locale = Locale(identifier: identifier)
            for options in FormatOptions.allCombinations(includingSeconds: true) {
                let pattern = options.pattern(locale: locale, calendarWeekLabel: "KW")
                let match = FormatOptions.matching(pattern, locale: locale, calendarWeekLabel: "KW", includingSeconds: true)
                #expect(match == options, "\(identifier): \(pattern)")
            }
        }
    }

    @MainActor @Test func formatOptionsCustomPatternIsNotRecognized() {
        let de = Locale(identifier: "de_DE")
        #expect(FormatOptions.matching("yyyy-MM-dd HH:mm", locale: de, calendarWeekLabel: "KW", includingSeconds: true) == nil)
        // Without seconds in the options, a pattern with seconds counts as custom.
        #expect(FormatOptions.matching("HH:mm:ss", locale: de, calendarWeekLabel: "KW", includingSeconds: false) == nil)
    }

    // MARK: - Helpers

    private func makeDate(hour: Int, minute: Int) -> Date {
        Calendar.current.date(from: DateComponents(year: 2026, month: 1, day: 15, hour: hour, minute: minute))!
    }
}
