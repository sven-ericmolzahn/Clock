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
                converterField

                Divider()

                ForEach(appState.worldClocks) { clock in
                    WorldClockRow(clock: clock, overrideDate: converterDate)
                }
            }
        }
    }

    // MARK: - Update Check

    @ViewBuilder
    private var updateControl: some View {
        let checker = appState.updateChecker
        switch checker.state {
        case .idle:
            Button("Check for updates...") {
                checker.check()
            }
        case .checking:
            HStack(spacing: 4) {
                ProgressView()
                    .controlSize(.small)
                Text("Checking…")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        case .upToDate:
            HStack(spacing: 4) {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                Text("Up to date")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            .onTapGesture { checker.reset() }
        case .updateAvailable(let version, let url):
            Link(destination: url) {
                Label("Update to \(version)", systemImage: "arrow.down.circle.fill")
            }
        case .error:
            Button {
                checker.check()
            } label: {
                Label("Retry update check", systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.orange)
            }
        }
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
