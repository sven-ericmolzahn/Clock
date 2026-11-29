import ServiceManagement
import SwiftUI

struct GeneralSettingsTab: View {
    @Environment(AppState.self) private var appState
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled

    var body: some View {
        @Bindable var appState = appState

        Form {
            Section("Menu Bar Format") {
                FormatOptionsView(
                    formatString: $appState.menuBarFormat,
                    externalSeconds: $appState.showSeconds,
                    currentDate: appState.currentDate
                )
                Toggle("Show world clocks before local time", isOn: $appState.worldClocksFirst)
            }

            Section("World Clock Format") {
                FormatOptionsView(
                    formatString: $appState.worldClockFormat,
                    showsCalendarWeek: false,
                    currentDate: appState.currentDate
                )
            }

            Section("System") {
                Toggle("Launch at login", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, newValue in
                        do {
                            if newValue {
                                try SMAppService.mainApp.register()
                            } else {
                                try SMAppService.mainApp.unregister()
                            }
                        } catch {
                            launchAtLogin = SMAppService.mainApp.status == .enabled
                        }
                    }
            }
        }
        .formStyle(.grouped)
    }
}
