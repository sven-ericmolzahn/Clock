<p align="center">
  <img src="screenshots/app-icon.png" width="128" alt="Clock app icon">
</p>

<h1 align="center">Clock</h1>

<p align="center">
  <a href="https://github.com/sven-ericmolzahn/Clock/actions/workflows/release.yml"><img src="https://github.com/sven-ericmolzahn/Clock/actions/workflows/release.yml/badge.svg" alt="Build"></a>
  <a href="https://github.com/sven-ericmolzahn/Clock/actions/workflows/ci.yml"><img src="https://github.com/sven-ericmolzahn/Clock/actions/workflows/ci.yml/badge.svg" alt="Tests"></a>
  <a href="https://github.com/sven-ericmolzahn/Clock/releases/latest"><img src="https://img.shields.io/github/v/release/sven-ericmolzahn/Clock" alt="Release"></a>
  <a href="LICENSE"><img src="https://img.shields.io/github/license/sven-ericmolzahn/Clock" alt="License: MIT"></a>
</p>

<p align="center">A lightweight macOS menubar app for keeping track of time across the world.</p>

Clock lives in your menu bar and shows the current time just the way you like it. Click it to see your world clocks next to a calendar, then zoom from the month to a single day to find out who is working, asleep or off. Teams spread across countries can turn on sprint planning to see how many person-days they really have.

## Screenshots

| Month | Sprint | Day |
|:-:|:-:|:-:|
| <img src="screenshots/panel-month.png" width="290" alt="Month view: calendar with sprints as bands, person-days next to them, and world clocks below"> | <img src="screenshots/panel-sprint.png" width="290" alt="Sprint view: one row per team with days off, and how many people are present each day"> | <img src="screenshots/panel-day.png" width="290" alt="Day view: working hours, waking hours and night in every place, with shared working hours"> |

| Settings: Menu Bar | Settings: World Clocks |
|:-:|:-:|
| <img src="screenshots/settings-menu-bar.png" width="400" alt="Menu bar settings with a live preview and format choices shown as examples"> | <img src="screenshots/settings-world-clocks.png" width="400" alt="World clocks settings with a list of places and a map to add more"> |

## Features

### Menu bar
- **Simple format options** — pick date, weekday, calendar week, and 12- or 24-hour time, each shown with a live example; the result follows your language automatically
- **Custom format** — build your own pattern from components if the options aren't enough
- **World clocks in the menu bar** — show selected clocks next to your local time, before or after it

### Panel: three views of the same time
- **Month** — a calendar with calendar weeks and days off, and your world clocks below it; dark tiles mean it's night there
- **Sprint** *(optional)* — a timeline of the sprint's workdays with one row per team
- **Day** — a timeline of 24 hours that shows when each place works, is awake or sleeps, and when working hours overlap; drag the line or type a time (e.g. "15:00") to convert it everywhere
- **Jump between them** — double-click a day, or click a sprint's number or a date in the sprint; the selected day stays the same
- **Copy a time** — click any world clock's time to copy it
- **Public holidays** — for each clock's country and region, from the Nager.Date API
- **Update notice** — a banner appears when a new version is available, with release notes in your language

### Sprint planning
- **Person-days at a glance** — next to every sprint in the calendar, with the days lost to holidays
- **Set up in the panel** — length, start and team sizes, right where you see the effect
- **Custom sprints** — drag across days in the calendar, e.g. for a Christmas sprint
- **Bridge days** — click a day in the sprint view to mark a team as off, or as working despite a holiday

### Settings
- **In the same style as the panel** — General, Menu Bar and World Clocks, with a live preview of your menu bar
- **Add places** by clicking an interactive map or searching by name
- **Drag to reorder** and **rename** clocks inline
- **Holiday region** per clock (e.g. Scotland or Bavaria), so regional public holidays only count where they apply
- **Automatic updates** — install in the background, get notified, or don't check
- **Launch at login** — Clock asks once on first launch
- **Localized** in English, German, French, Spanish, and Italian

## Installation

### Homebrew

```bash
brew install --cask sven-ericmolzahn/clock/clock
```

Homebrew asks once whether you trust the cask, because it comes from its own tap.

### Download

Download the latest DMG from the [Releases](https://github.com/sven-ericmolzahn/Clock/releases) page, open it, and drag Clock to your Applications folder.

### Build from source

Requires macOS 26.1 and Xcode 26.

```bash
git clone https://github.com/sven-ericmolzahn/Clock.git
cd Clock
xcodebuild -project Clock.xcodeproj -scheme Clock build
```

Or open `Clock.xcodeproj` in Xcode and press Cmd+R.

## Run Tests

```bash
xcodebuild -project Clock.xcodeproj -scheme Clock -destination 'platform=macOS' test
```

## Architecture

Clock is a SwiftUI menubar-only app (`LSUIElement = YES`) with no dock icon or main window.

- **AppState** — `@Observable` singleton managing settings, world clocks, sprints and capacity, a 1-second timer, the holiday service, and the updater
- **MenuBarPanel** — the popover shown when clicking the menubar icon; switches between `MonthView`, `SprintView` and `DayView`, which share one `PanelModel` (selected day, month and time)
- **SprintBox** — capacity and setup of the selected sprint, below month and sprint view
- **DayTimeline** — working hours, phases of the day and overlaps across time zones, without any UI
- **WorldClock** — `Codable` model storing label, timezone identifier, country code, menu bar visibility, team size, holiday region, and manually changed days off
- **Sprint** — `Codable` model for a sprint window; AppState resolves the current sprint from the cadence and custom sprints
- **HolidayService** — fetches public holidays per country and year from the Nager.Date API, with a timezone-to-country fallback via the system zone.tab file
- **FormatOptions** — turns the simple format options into a localized ICU pattern and recognizes existing patterns; `FormatBuilderView` remains for custom formats
- **AppUpdater** — wraps [Sparkle](https://sparkle-project.org) for update checks, signature verification, installation and relaunch; the release workflow publishes the signed feed (`appcast.xml`) with each release
- **LaunchAtLogin** — login item via `SMAppService` and the one-time question for new users
- **MapTimeZonePicker** — interactive MapKit map with floating overlay cards for adding clocks by click or search
- **SettingsView** — settings window with `GeneralSettings` (sprint planning, launch at login, updates), `MenuBarSettings` (formats with preview) and `WorldClocksSettings` (places and map), built from the boxes and rows in `SettingsComponents`
- **Theme** — colours and controls shared by panel and settings

Settings, world clocks, and sprints are persisted via UserDefaults. Formats are stored as ICU date patterns.

## Releasing

1. Write release notes in `release-notes/vX.Y.Z.md`, plus translations as `vX.Y.Z.de.md` and so on. They appear in the update window and on the GitHub release. Without them, the commit titles are used.
2. Push `main`, then push a tag `vX.Y.Z`. GitHub Actions builds, signs and notarizes the app, publishes the release with its signed update feed, and updates the Homebrew tap.

## Contributing

Contributions are welcome. To get started:

1. Fork the repository
2. Open `Clock.xcodeproj` in Xcode 26 — it will auto-sign with your personal development certificate
3. Create a feature branch and make your changes
4. Make sure the project builds cleanly
5. Open a pull request with a clear description of what you changed and why

If you're planning a larger change, consider opening an issue first to discuss the approach.

## License

This project is licensed under the [MIT License](LICENSE).
