import SwiftUI

enum PanelTab: Hashable {
    case clocks
    case sprint
}

struct MenuBarPanel: View {
    @Environment(AppState.self) private var appState
    @State private var converterInput = ""
    @FocusState private var isConverterFocused: Bool
    @State private var selectedTab: PanelTab = .clocks

    var body: some View {
        VStack(spacing: 12) {
            if appState.sprintEnabled {
                Picker("", selection: $selectedTab) {
                    Text("Clocks").tag(PanelTab.clocks)
                    Text("Sprint").tag(PanelTab.sprint)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }

            if selectedTab == .sprint && appState.sprintEnabled {
                SprintView()
            } else {
                clocksContent
            }

            Divider()

            if case .updateAvailable(let version, let url) = appState.updateChecker.state {
                updateBanner(version: version, url: url)
            }

            HStack(spacing: 8) {
                SettingsLink {
                    Text("Settings...")
                }
                Spacer()
                updateControl
                Button("Quit") {
                    NSApplication.shared.terminate(nil)
                }
            }
        }
        .padding()
        .frame(minWidth: panelMinWidth, idealWidth: panelIdealWidth)
        .onChange(of: appState.sprintEnabled) { _, enabled in
            if !enabled { selectedTab = .clocks }
        }
    }

    private var isSprintTabActive: Bool {
        appState.sprintEnabled && selectedTab == .sprint
    }

    private var panelMinWidth: CGFloat {
        isSprintTabActive ? 360 : 250
    }

    private var panelIdealWidth: CGFloat {
        isSprintTabActive ? 400 : 300
    }

    @ViewBuilder
    private var clocksContent: some View {
        VStack(spacing: 12) {
            CalendarView()

            if !appState.worldClocks.isEmpty {
                // One divider per section: calendar | converter + clocks | footer.
                // The converter sits with the clocks because it drives their times.
                Divider()

                converterField

                ForEach(appState.worldClocks) { clock in
                    WorldClockRow(clock: clock, overrideDate: converterDate)
                }
            }
        }
    }

    // MARK: - Update Check

    /// Compact icon-only control so the footer always fits Settings and Quit.
    /// The state is spelled out in the tooltip; an available update gets its
    /// own banner above the footer.
    @ViewBuilder
    private var updateControl: some View {
        let checker = appState.updateChecker
        switch checker.state {
        case .checking:
            ProgressView()
                .controlSize(.small)
                .frame(width: 22, height: 22)
                .help("Checking for updates…")
        case .idle, .upToDate, .updateAvailable, .error:
            Button {
                checker.check()
            } label: {
                updateIcon(for: checker.state)
                    .frame(width: 22, height: 22)
            }
            .buttonStyle(.borderless)
            .help(updateHelp(for: checker.state))
        }
    }

    @ViewBuilder
    private func updateIcon(for state: UpdateChecker.State) -> some View {
        switch state {
        case .upToDate:
            Image(systemName: "checkmark.circle")
                .foregroundStyle(.green)
        case .updateAvailable:
            Image(systemName: "arrow.down.circle")
                .foregroundStyle(Color.accentColor)
        case .error:
            Image(systemName: "exclamationmark.triangle")
                .foregroundStyle(.orange)
        case .idle, .checking:
            Image(systemName: "arrow.triangle.2.circlepath")
                .foregroundStyle(.secondary)
        }
    }

    private func updateHelp(for state: UpdateChecker.State) -> String {
        switch state {
        case .upToDate:
            String(localized: "Clock is up to date. Click to check again.")
        case .updateAvailable(let version, _):
            String(localized: "Version \(version) is available. Click to check again.")
        case .error:
            String(localized: "The update check failed. Click to try again.")
        case .idle, .checking:
            String(localized: "Check for updates")
        }
    }

    private func updateBanner(version: String, url: URL) -> some View {
        Link(destination: url) {
            HStack(spacing: 6) {
                Image(systemName: "arrow.down.circle.fill")
                Text("Version \(version) is available")
                Spacer(minLength: 0)
                Text("Download")
                    .fontWeight(.medium)
            }
            .font(.callout)
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(Color.accentColor.opacity(0.15), in: RoundedRectangle(cornerRadius: 6))
        }
        .buttonStyle(.plain)
        .foregroundStyle(Color.accentColor)
    }

    // MARK: - Converter

    private var converterField: some View {
        HStack(spacing: 6) {
            Image(systemName: "arrow.right.arrow.left.circle")
                .foregroundStyle(converterDate != nil ? Color.accentColor : Color.secondary)
            TextField("Convert a time (e.g. 15:00)", text: $converterInput)
                .textFieldStyle(.plain)
                .focused($isConverterFocused)
            if !converterInput.isEmpty {
                if converterDate == nil {
                    Image(systemName: "exclamationmark.circle")
                        .foregroundStyle(.red)
                        .font(.caption)
                }
                Button {
                    converterInput = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(6)
        .background(.fill.quaternary, in: RoundedRectangle(cornerRadius: 6))
    }

    private var converterDate: Date? {
        let trimmed = converterInput.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return nil }
        return Self.parseTime(trimmed, relativeTo: appState.currentDate)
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
