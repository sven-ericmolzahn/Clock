import SwiftUI

struct WorldClocksSettingsTab: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        @Bindable var appState = appState
        VStack(spacing: 0) {
            if appState.worldClocks.isEmpty {
                ContentUnavailableView(
                    "No World Clocks",
                    systemImage: "globe",
                    description: Text("Click the map below to add a world clock.")
                )
            } else {
                List {
                    ForEach($appState.worldClocks) { $clock in
                        WorldClockCard(
                            clock: $clock,
                            onDelete: {
                                if let index = appState.worldClocks.firstIndex(where: { $0.id == clock.id }) {
                                    withAnimation(.snappy) {
                                        appState.removeWorldClocks(at: IndexSet(integer: index))
                                    }
                                }
                            }
                        )
                        .listRowSeparator(.hidden)
                        // With the plain list's own inset this lines up with the
                        // grouped forms in the other tabs (20 pt from the edge).
                        .listRowInsets(EdgeInsets(top: 5, leading: 12, bottom: 5, trailing: 12))
                        .listRowBackground(Color.clear)
                    }
                    .onMove { source, destination in
                        appState.moveWorldClocks(from: source, to: destination)
                    }
                }
                .listStyle(.plain)
            }

            Divider()

            MapTimeZonePicker()
        }
    }
}

private struct WorldClockCard: View {
    @Environment(AppState.self) private var appState
    @Binding var clock: WorldClock
    var onDelete: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top) {
                Text(clock.flagEmoji ?? "🌐")
                    .font(.title3)
                VStack(alignment: .leading, spacing: 2) {
                    TextField("Label", text: $clock.label)
                        .font(.system(.body, weight: .semibold))
                        .textFieldStyle(.plain)
                    Text(friendlyTimezone)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button(action: onDelete) {
                    Image(systemName: "xmark")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 18, height: 18)
                        .background(.fill.tertiary, in: Circle())
                }
                .buttonStyle(.plain)
            }

            Divider()

            // Rows use the same type and controls as the grouped forms in the other tabs.
            Toggle("Show in Menu Bar", isOn: $clock.showInMenuBar)
                .toggleStyle(.switch)
                .controlSize(.mini)

            if appState.sprintEnabled {
                Divider()
                HStack {
                    Text("Team size")
                    Spacer()
                    Text("\(clock.teamSize)")
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .frame(minWidth: 18, alignment: .trailing)
                    Stepper("", value: $clock.teamSize, in: 0...99)
                        .labelsHidden()
                }
            }

            // Only countries with regional holidays need a region.
            let regions = appState.holidayService.regions(for: clock)
            if !regions.isEmpty || clock.region != nil {
                Divider()
                Picker("Holiday region", selection: $clock.region) {
                    Text("Whole country").tag(String?.none)
                    ForEach(regionChoices(regions), id: \.self) { code in
                        Text(code).tag(String?.some(code))
                    }
                }
                .pickerStyle(.menu)
                .help("Regional public holidays only count for clocks in that region.")
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 10)
        .background(.fill.quaternary, in: RoundedRectangle(cornerRadius: 10))
        .onAppear { appState.holidayService.fetchIfNeeded(for: clock) }
    }

    /// Regions from the holiday data, plus the saved one if it is no longer listed.
    private func regionChoices(_ regions: [String]) -> [String] {
        guard let current = clock.region, !regions.contains(current) else { return regions }
        return regions + [current]
    }

    private var friendlyTimezone: String {
        guard let tz = clock.timeZone else { return clock.timeZoneIdentifier }
        let seconds = tz.secondsFromGMT()
        let hours = seconds / 3600
        let minutes = abs(seconds / 60 % 60)
        let sign = hours >= 0 ? "+" : ""
        let utc = minutes == 0 ? "UTC\(sign)\(hours)" : "UTC\(sign)\(hours):\(String(format: "%02d", minutes))"
        return utc
    }
}
