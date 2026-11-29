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

Clock lives in your menu bar and shows the current time just the way you like it. Click it for a month calendar with week numbers and all your world clocks at a glance, complete with country flags, day/night indicators, and upcoming public holidays. Teams spread across countries can turn on sprint planning to see who is available when.

## Screenshots

| Menu Bar Panel | Sprint Planning |
|:-:|:-:|
| <img src="screenshots/menubar-panel.png" width="346" alt="Menu bar panel with calendar, time converter, and world clocks with flags and holidays"> | <img src="screenshots/menubar-sprint.png" width="446" alt="Sprint tab showing team availability and capacity across offices"> |

| Settings — General | Settings — World Clocks | Settings — Sprint |
|:-:|:-:|:-:|
| <img src="screenshots/settings-general.png" width="298" alt="General settings: choose date, weekday, calendar week, and time for the menu bar"> | <img src="screenshots/settings-world-clocks.png" width="298" alt="World clocks settings with cards and map picker"> | <img src="screenshots/settings-sprint.png" width="298" alt="Sprint settings with cadence and custom sprints"> |

## Features

### Menu bar
- **Simple format options** — pick date, weekday, calendar week, and 12- or 24-hour time, each shown with a live example; the result follows your language automatically
- **Custom format** — build your own pattern from components if the options aren't enough
- **World clocks in the menu bar** — show selected clocks next to your local time, before or after it

### Panel
- **Month calendar** with calendar weeks and today highlighted
- **World clocks** with country flags, day/night indicator, offset to local time, and a tomorrow/yesterday badge
- **Public holidays** — the next public holiday for each clock's country, fetched from the Nager.Date API
- **Quick time converter** — type a time (e.g. "15:00") and instantly see it in every configured timezone
- **Update check** — one click tells you whether a newer release is available

### Sprint planning (optional)
- **Team availability** — a grid of workdays per office for the current sprint, with public holidays marked
- **Capacity** — available person-days based on each office's team size
- **Cadence and custom sprints** — set a regular sprint length or add irregular sprints like a Christmas sprint

### Settings
- **Add cities** by clicking an interactive map or searching by name
- **Drag to reorder** and **rename** clocks inline
- **Holiday region** per clock (e.g. Scotland or Bavaria), so regional public holidays only count where they apply
- **Launch at login**
- **Localized** in English, German, French, Spanish, and Italian

## Installation

### Homebrew

```bash
brew tap sven-ericmolzahn/clock
brew install --cask clock
```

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

- **AppState** — `@Observable` singleton managing settings, world clocks, sprint settings, a 1-second timer, the holiday service, and the update checker
- **MenuBarPanel** — the popover shown when clicking the menubar icon: Clocks tab (calendar, time converter, world clocks), optional Sprint tab, and the settings/update/quit footer
- **WorldClock** — `Codable` model storing label, timezone identifier, country code, menu bar visibility, and team size
- **Sprint** — `Codable` model for a sprint window; AppState resolves the current sprint from the cadence and custom sprints
- **HolidayService** — fetches upcoming public holidays per country from the Nager.Date API, with a timezone-to-country fallback via the system zone.tab file
- **FormatOptions** — turns the simple format options into a localized ICU pattern and recognizes existing patterns; `FormatBuilderView` remains for custom formats
- **UpdateChecker** — compares the app version with the latest GitHub release
- **MapTimeZonePicker** — interactive MapKit map with floating overlay cards for adding clocks by click or search
- **Settings** — tabbed window with General (menu bar and world clock formats, launch at login), World Clocks (card-based list with inline editing, reorder, menu bar toggle, team size), and Sprint (cadence and custom sprints)

Settings, world clocks, and sprints are persisted via UserDefaults. Formats are stored as ICU date patterns.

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
