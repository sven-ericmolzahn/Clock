import SwiftUI

struct MenuBarPanel: View {
    @Environment(AppState.self) private var appState
    @State private var panel = PanelModel(today: Calendar.current.startOfDay(for: Date()))

    /// Without sprint planning there is no sprint view to show.
    private var mode: PanelMode {
        appState.panelMode == .sprint && !appState.sprintEnabled ? .month : appState.panelMode
    }

    var body: some View {
        VStack(spacing: 10) {
            modePicker
            titleBar

            switch mode {
            case .month:
                MonthView(panel: panel)
                SprintBox(panel: panel, mode: .month)
                if !appState.worldClocks.isEmpty {
                    ClockTiles(isEditing: panel.isEditingSprint && appState.sprintEnabled)
                }
            case .sprint:
                SprintView(panel: panel)
                SprintBox(panel: panel, mode: .sprint)
            case .day:
                DayView(panel: panel)
                if !appState.worldClocks.isEmpty {
                    DayBox(panel: panel)
                }
            }

            footer
        }
        .padding((Theme.panelWidth - Theme.contentWidth) / 2)
        .frame(width: Theme.panelWidth)
        // A new day: don't stay on yesterday, unless the user is looking at another day.
        .onChange(of: appState.today) { yesterday, today in
            if panel.selectedDay == yesterday { panel.reveal(today) }
        }
        .onChange(of: appState.panelMode) { _, mode in
            panel.draft = nil
            if mode == .day { panel.isEditingSprint = false }
            panel.reveal(panel.selectedDay)
        }
    }

    // MARK: - Header

    private var modePicker: some View {
        @Bindable var appState = appState
        var options: [(PanelMode, String)] = [(.month, String(localized: "Month"))]
        if appState.sprintEnabled { options.append((.sprint, String(localized: "Sprint"))) }
        options.append((.day, String(localized: "Day")))
        return PanelSegments(
            options: options,
            selection: Binding(get: { mode }, set: { appState.panelMode = $0 }),
            fillsWidth: true
        )
        .accessibilityElement(children: .contain)
        .accessibilityLabel("View")
    }

    private var titleBar: some View {
        HStack(spacing: 2) {
            Text(title)
                .font(.title3.weight(.semibold))
                .lineLimit(1)
            Spacer()
            Button("Today") { panel.goToToday(appState.today) }
                .buttonStyle(PanelButtonStyle())
                .padding(.trailing, 4)
            stepButton("chevron.left", forward: false, label: "Back")
            stepButton("chevron.right", forward: true, label: "Forward")
        }
    }

    private var title: String {
        switch mode {
        case .month: DateText.string(panel.displayedMonth, template: "yMMMM")
        case .sprint: appState.sprint(at: panel.selectedDay).dateRangeText
        case .day: DateText.string(panel.selectedDay, template: "EEEEdMMM")
        }
    }

    private func stepButton(_ symbol: String, forward: Bool, label: LocalizedStringKey) -> some View {
        Button {
            panel.draft = nil
            panel.step(forward: forward, mode: mode, state: appState)
        } label: {
            Image(systemName: symbol)
                .fontWeight(.semibold)
        }
        .buttonStyle(PanelIconButtonStyle())
        .buttonRepeatBehavior(.enabled)
        .help(label)
        .accessibilityLabel(label)
    }

    // MARK: - Footer

    private var footer: some View {
        VStack(spacing: 8) {
            Divider()
            if let version = appState.updater.availableVersion {
                updateBanner(version: version)
            } else if let version = appState.updater.updatedToVersion {
                updatedNote(version: version)
            }
            HStack(spacing: 4) {
                SettingsLink {
                    Image(systemName: "gearshape")
                }
                .buttonStyle(PanelIconButtonStyle())
                .help("Settings...")
                .accessibilityLabel("Settings...")

                Button {
                    appState.updater.checkForUpdates()
                } label: {
                    Image(systemName: "arrow.triangle.2.circlepath")
                }
                .buttonStyle(PanelIconButtonStyle())
                .help("Check for updates")
                .accessibilityLabel("Check for updates")
                .disabled(!appState.updater.isRunning)

                Spacer()

                Button {
                    NSApplication.shared.terminate(nil)
                } label: {
                    Image(systemName: "power")
                }
                .buttonStyle(PanelIconButtonStyle())
                .help("Quit")
                .accessibilityLabel("Quit")
            }
        }
    }

    private func updateBanner(version: String) -> some View {
        Button {
            appState.updater.checkForUpdates()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "arrow.down.circle.fill")
                Text("Version \(version) is available")
                    .lineLimit(1)
                Spacer(minLength: 0)
                Text("Install…")
                    .fontWeight(.medium)
            }
            .font(.callout)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Theme.band, in: RoundedRectangle(cornerRadius: 8))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// Shown once after an update, until it is clicked or closed.
    private func updatedNote(version: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "sparkles")
                .foregroundStyle(Theme.accent)
            Text("Updated to version \(version)")
                .lineLimit(1)
            Spacer(minLength: 0)
            Button("What's new") { appState.updater.showReleaseNotes() }
                .buttonStyle(PanelButtonStyle())
            Button {
                appState.updater.dismissUpdateNote()
            } label: {
                Image(systemName: "xmark")
            }
            .buttonStyle(PanelIconButtonStyle())
            .help("Close")
            .accessibilityLabel("Close")
        }
        .font(.callout)
        .padding(.leading, 10)
        .padding(.trailing, 4)
        .padding(.vertical, 4)
        .background(.fill.quaternary, in: RoundedRectangle(cornerRadius: 8))
    }

    // MARK: - Parsing

    /// The local start of a day given as "yyyy-MM-dd".
    static func date(fromDayKey key: String) -> Date? {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }

    /// Parses a time string into a Date on the same calendar day as `reference`, in the local timezone.
    static func parseTime(_ input: String, relativeTo reference: Date) -> Date? {
        let calendar = Calendar.current

        // Try common time formats
        let formats = ["HH:mm", "H:mm", "HH.mm", "H.mm", "h:mm a", "h:mma", "h a", "ha", "HHmm", "HH"]
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.defaultDate = reference

        for format in formats {
            formatter.dateFormat = format
            if let parsed = formatter.date(from: input) {
                let components = calendar.dateComponents([.hour, .minute], from: parsed)
                guard let hour = components.hour, let minute = components.minute else { continue }
                return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: reference)
            }
        }

        // Try bare number as hour (e.g. "9" → 09:00, "15" → 15:00)
        if let hour = Int(input), (0...23).contains(hour) {
            return calendar.date(bySettingHour: hour, minute: 0, second: 0, of: reference)
        }

        return nil
    }
}
