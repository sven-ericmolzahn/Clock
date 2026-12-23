import SwiftUI

struct WorldClocksSettings: View {
    @Environment(AppState.self) private var appState

    private static let rowHeight: CGFloat = 58
    private static let maxVisibleRows = 5

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            if !appState.worldClocks.isEmpty {
                clocks
            }
            VStack(alignment: .leading, spacing: 6) {
                Text(appState.worldClocks.isEmpty ? "Add your first world clock" : "Add a place")
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.horizontal, 2)
                MapTimeZonePicker()
                    .frame(height: appState.worldClocks.isEmpty ? 420 : 290)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            }
        }
    }

    private var clocks: some View {
        VStack(spacing: 4) {
            HStack {
                Text("Places")
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                // Heads the column of switches.
                Text("In menu bar")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.trailing, 44)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 2)

            List {
                ForEach(appState.worldClocks) { clock in
                    ClockSettingsRow(clock: appState.binding(for: clock)) {
                        withAnimation(.snappy) { appState.removeWorldClock(clock.id) }
                    }
                    .frame(height: Self.rowHeight - 6)
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 3, leading: 0, bottom: 3, trailing: 0))
                }
                .onMove { source, destination in
                    appState.moveWorldClocks(from: source, to: destination)
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .contentMargins(.horizontal, 0, for: .scrollContent)
            .environment(\.defaultMinListRowHeight, Self.rowHeight)
            // The plain list insets its rows by 8 pt; line them up with the rest.
            .padding(.horizontal, -8)
            .frame(height: listHeight)
            .scrollDisabled(appState.worldClocks.count <= Self.maxVisibleRows)
        }
    }

    /// Half a row extra shows that there is more to scroll to.
    private var listHeight: CGFloat {
        let count = appState.worldClocks.count
        return (count > Self.maxVisibleRows ? CGFloat(Self.maxVisibleRows) + 0.5 : CGFloat(count)) * Self.rowHeight
    }
}

private struct ClockSettingsRow: View {
    @Environment(AppState.self) private var appState
    @Binding var clock: WorldClock
    let onDelete: () -> Void

    @State private var isHovering = false
    @FocusState private var isEditingLabel: Bool

    var body: some View {
        let time = PlaceTime(clock: clock, date: appState.currentDate, format: appState.worldClockFormat)
        HStack(spacing: 10) {
            timeTile(time)

            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 5) {
                    Text(clock.flagEmoji ?? "🌐")
                    TextField("Label", text: $clock.label)
                        .textFieldStyle(.plain)
                        .fontWeight(.semibold)
                        .focused($isEditingLabel)
                        .onSubmit { isEditingLabel = false }
                }
                HStack(spacing: 4) {
                    Text(utcOffset)
                        .monospacedDigit()
                    regionMenu
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }

            Toggle("Show in Menu Bar", isOn: $clock.showInMenuBar)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
                .tint(Theme.accent)
                .help("Show in Menu Bar")

            Button(action: onDelete) {
                Image(systemName: "trash")
            }
            .buttonStyle(PanelIconButtonStyle())
            .help("Remove \(clock.label)")
            .accessibilityLabel("Remove \(clock.label)")
        }
        .padding(.leading, 6)
        .padding(.trailing, 8)
        .frame(maxHeight: .infinity)
        .background(isHovering ? AnyShapeStyle(.fill.tertiary) : AnyShapeStyle(.fill.quaternary), in: RoundedRectangle(cornerRadius: 12))
        .onHover { isHovering = $0 }
        .help("Drag to reorder")
        .onAppear { appState.holidayService.fetchIfNeeded(for: clock) }
    }

    /// Day or night there, in the colours of the panel's tiles.
    private func timeTile(_ time: PlaceTime) -> some View {
        Text(time.text)
            .font(.callout.weight(.medium).monospacedDigit())
            .foregroundStyle(time.isDaytime ? AnyShapeStyle(.primary) : AnyShapeStyle(Theme.onNight))
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .padding(.horizontal, 6)
            .frame(width: 72, height: 40)
            .background(time.isDaytime ? AnyShapeStyle(Theme.band) : AnyShapeStyle(Theme.night), in: RoundedRectangle(cornerRadius: 8))
    }

    /// Only countries with regional holidays need a region.
    @ViewBuilder
    private var regionMenu: some View {
        let regions = appState.holidayService.regions(for: clock)
        if !regions.isEmpty || clock.region != nil {
            Text(verbatim: "·")
            Menu {
                Picker("Holiday region", selection: $clock.region) {
                    Text("Whole country").tag(String?.none)
                    ForEach(choices(regions), id: \.self) { code in
                        Text(code).tag(String?.some(code))
                    }
                }
                .pickerStyle(.inline)
            } label: {
                HStack(spacing: 3) {
                    Text("Holidays: \(clock.region ?? String(localized: "Whole country"))")
                    Image(systemName: "chevron.up.chevron.down")
                        .imageScale(.small)
                }
                .font(.caption)
                .contentShape(Rectangle())
            }
            .menuStyle(.button)
            .buttonStyle(.plain)
            .fixedSize()
            .help("Regional public holidays only count for clocks in that region.")
        }
    }

    /// Regions from the holiday data, plus the saved one if it is no longer listed.
    private func choices(_ regions: [String]) -> [String] {
        guard let current = clock.region, !regions.contains(current) else { return regions }
        return regions + [current]
    }

    private var utcOffset: String {
        guard let timeZone = clock.timeZone else { return clock.timeZoneIdentifier }
        let minutes = timeZone.secondsFromGMT() / 60
        let hours = "UTC\(minutes < 0 ? "−" : "+")\(abs(minutes) / 60)"
        return minutes % 60 == 0 ? hours : hours + String(format: ":%02d", abs(minutes) % 60)
    }
}
