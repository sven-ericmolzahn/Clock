import SwiftUI

/// How times look: in the menu bar, and for world clocks everywhere.
struct MenuBarSettings: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        @Bindable var appState = appState

        VStack(spacing: 18) {
            MenuBarPreview(text: appState.menuBarText)

            FormatOptionsBox(
                title: "Local time",
                formatString: $appState.menuBarFormat,
                externalSeconds: $appState.showSeconds,
                currentDate: appState.currentDate
            ) {}

            FormatOptionsBox(
                title: "World Clocks",
                footer: "Also used in the panel. Under World Clocks you choose which ones appear in the menu bar.",
                formatString: $appState.worldClockFormat,
                showsCalendarWeek: false,
                currentDate: appState.currentDate
            ) {
                SettingsToggle("Show world clocks before local time", isOn: $appState.worldClocksFirst)
            }
        }
    }
}

/// A piece of desktop with the menu bar text exactly as it will appear.
private struct MenuBarPreview: View {
    let text: String

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Spacer(minLength: 0)
                Text(text)
                    .fontWeight(.medium)
                    .monospacedDigit()
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(.white.opacity(0.2), in: RoundedRectangle(cornerRadius: 5))
                Group {
                    Image(systemName: "wifi")
                    Image(systemName: "switch.2")
                }
                .font(.callout)
                .opacity(0.75)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 12)
            .frame(height: 30)
            .background(Color(red: 0.07, green: 0.08, blue: 0.23).opacity(0.45))
            Spacer(minLength: 0)
        }
        .frame(height: 64)
        // The colours of the app icon: night above, first daylight below.
        .background(
            LinearGradient(
                colors: [
                    Color(red: 0.24, green: 0.29, blue: 0.72),
                    Color(red: 0.17, green: 0.20, blue: 0.53),
                    Color(red: 0.88, green: 0.55, blue: 0.30),
                ],
                startPoint: .topLeading, endPoint: UnitPoint(x: 0.9, y: 1.9)
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Preview")
        .accessibilityValue(text)
    }
}
