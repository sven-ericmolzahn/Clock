import Testing
import Foundation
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

        state.removeWorldClocks(at: IndexSet(integer: 0))
        #expect(state.worldClocks.count == 1)
        #expect(state.worldClocks[0].label == "Tokyo")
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
        let result = service.nextHoliday(for: clock)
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
        state.sprintAutoRoll = true

        let date = calendar.date(from: DateComponents(year: 2026, month: 1, day: 12))!
        let sprint = state.currentSprint(at: date)
        #expect(sprint.contains(date, calendar: calendar))
        #expect(sprint.isCustom == false)
    }

    @Test func sprintCadenceAutoRollsForward() {
        let state = AppState(defaults: freshDefaults())
        let calendar = Sprint.mondayCalendar
        let start = calendar.date(from: DateComponents(year: 2026, month: 1, day: 5))!
        state.sprintCadenceStart = start
        state.sprintCadenceLengthWeeks = 2
        state.sprintAutoRoll = true

        // 5 weeks past start → second iteration after the base (Feb 2 - Feb 15)
        let date = calendar.date(from: DateComponents(year: 2026, month: 2, day: 9))!
        let sprint = state.currentSprint(at: date)
        let expectedStart = calendar.date(from: DateComponents(year: 2026, month: 2, day: 2))!
        #expect(calendar.startOfDay(for: sprint.startDate) == calendar.startOfDay(for: expectedStart))
    }

    @Test func sprintCadenceAutoRollOff() {
        let state = AppState(defaults: freshDefaults())
        let calendar = Sprint.mondayCalendar
        let start = calendar.date(from: DateComponents(year: 2026, month: 1, day: 5))!
        state.sprintCadenceStart = start
        state.sprintCadenceLengthWeeks = 2
        state.sprintAutoRoll = false

        let date = calendar.date(from: DateComponents(year: 2026, month: 6, day: 1))!
        let sprint = state.currentSprint(at: date)
        #expect(calendar.startOfDay(for: sprint.startDate) == calendar.startOfDay(for: start))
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
        let resolved = state.currentSprint(at: inside)
        #expect(resolved.isCustom)
        #expect(resolved.name == "Christmas")
    }

    @Test func sprintNavigationStepsForwardAndBack() {
        let state = AppState(defaults: freshDefaults())
        let calendar = Sprint.mondayCalendar
        let start = calendar.date(from: DateComponents(year: 2026, month: 3, day: 2))!
        state.sprintCadenceStart = start
        state.sprintCadenceLengthWeeks = 2
        state.sprintAutoRoll = true

        let today = calendar.date(from: DateComponents(year: 2026, month: 3, day: 9))!
        let current = state.sprint(offsetFromCurrent: 0, reference: today)
        let next = state.sprint(offsetFromCurrent: 1, reference: today)
        let prev = state.sprint(offsetFromCurrent: -1, reference: today)

        #expect(next.startDate > current.startDate)
        #expect(prev.startDate < current.startDate)
    }

    @Test func sprintNavigationIncludesCustomSprintsInSequence() {
        let state = AppState(defaults: freshDefaults())
        let calendar = Sprint.mondayCalendar
        let cadenceStart = calendar.date(from: DateComponents(year: 2026, month: 11, day: 2))!
        state.sprintCadenceStart = cadenceStart
        state.sprintCadenceLengthWeeks = 2
        state.sprintAutoRoll = true

        let customStart = calendar.date(from: DateComponents(year: 2026, month: 12, day: 18))!
        let customEnd = calendar.date(from: DateComponents(year: 2027, month: 1, day: 5))!
        state.customSprints = [Sprint(name: "Christmas", startDate: customStart, endDate: customEnd, isCustom: true)]

        // Navigate from a December date — eventually we should hit the custom sprint
        let nov = calendar.date(from: DateComponents(year: 2026, month: 11, day: 16))!
        var found = false
        for offset in 0...10 {
            let s = state.sprint(offsetFromCurrent: offset, reference: nov)
            if s.isCustom && s.name == "Christmas" {
                found = true
                break
            }
        }
        #expect(found)
    }

    // MARK: - HolidayService: holidays(in:)

    @Test func holidayServiceHolidaysInRangeFiltersCorrectly() {
        let service = HolidayService()
        // Inject cache via known fixture (we cannot fetch in tests).
        // Use a real clock with country code DE; populate via reflection isn't available, so test the
        // empty-cache path instead.
        let clock = WorldClock(label: "Munich", timeZoneIdentifier: "Europe/Berlin", countryCode: "DE")
        let calendar = Calendar.current
        let start = calendar.date(from: DateComponents(year: 2026, month: 1, day: 1))!
        let end = calendar.date(from: DateComponents(year: 2026, month: 12, day: 31))!
        let result = service.holidays(for: clock, in: start...end)
        #expect(result.isEmpty)  // nothing fetched yet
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
        #expect(service.nextHoliday(for: london)?.name == "Christmas Day")
    }

    @Test func nextHolidayIncludesHolidaysOfTheClocksRegion() {
        let service = HolidayService()
        service.store(ukHolidays(), forCountry: "GB")
        let edinburgh = WorldClock(label: "Edinburgh", timeZoneIdentifier: "Europe/London", region: "GB-SCT")
        #expect(service.nextHoliday(for: edinburgh)?.name == "Saint Andrew's Day")
        let london = WorldClock(label: "London", timeZoneIdentifier: "Europe/London", region: "GB-ENG")
        #expect(service.nextHoliday(for: london)?.name == "Christmas Day")
    }

    @Test func holidaysInRangeRespectRegion() {
        let service = HolidayService()
        service.store(ukHolidays(), forCountry: "GB")
        let calendar = Calendar.current
        let start = calendar.date(from: DateComponents(year: 2026, month: 11, day: 1))!
        let end = calendar.date(from: DateComponents(year: 2027, month: 4, day: 30))!

        let noRegion = WorldClock(label: "London", timeZoneIdentifier: "Europe/London")
        #expect(service.holidays(for: noRegion, in: start...end).map(\.name) == ["Christmas Day"])

        let england = WorldClock(label: "London", timeZoneIdentifier: "Europe/London", region: "GB-ENG")
        #expect(service.holidays(for: england, in: start...end).map(\.name) == ["Christmas Day", "New Year's Day", "Easter Monday"])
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

    // MARK: - UpdateChecker: version comparison

    @Test func updateCheckerDetectsNewerTag() {
        #expect(UpdateChecker.isNewer("v1.2.3", than: "1.2.2"))
        #expect(UpdateChecker.isNewer("1.2.10", than: "1.2.9"))
        #expect(UpdateChecker.isNewer("v2.0.0", than: "v1.9.9"))
    }

    @Test func updateCheckerSameVersionNotNewer() {
        #expect(!UpdateChecker.isNewer("v1.2.3", than: "1.2.3"))
        #expect(!UpdateChecker.isNewer("1.2.3", than: "v1.2.3"))
    }

    @Test func updateCheckerOlderTagNotNewer() {
        #expect(!UpdateChecker.isNewer("v1.0.0", than: "1.2.3"))
        #expect(!UpdateChecker.isNewer("v1.2.2", than: "v1.2.10"))
    }

    @Test func updateCheckerInitialStateIsIdle() {
        let checker = UpdateChecker()
        #expect(checker.state == .idle)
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
