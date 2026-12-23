import ServiceManagement
import SwiftUI

struct GeneralSettings: View {
    @Environment(AppState.self) private var appState
    @State private var launchAtLogin = LaunchAtLogin.isEnabled

    var body: some View {
        @Bindable var appState = appState
        @Bindable var updater = appState.updater

        VStack(spacing: 18) {
            SettingsBox(
                "Panel",
                footer: "Adds sprints and the available person-days to the calendar. You set them up right in the panel."
            ) {
                SettingsToggle("Show sprint planning", isOn: $appState.sprintEnabled)
            }

            SettingsBox("System") {
                SettingsToggle("Launch at login", isOn: launchAtLoginBinding)
                if LaunchAtLogin.needsApproval {
                    HStack(spacing: 12) {
                        Text("Clock is turned off under Login Items in System Settings.")
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                        Button("Open…") { SMAppService.openSystemSettingsLoginItems() }
                            .buttonStyle(PanelButtonStyle())
                    }
                    .padding(.vertical, 8)
                }
            }

            SettingsBox("Updates", footer: description(of: updater.mode)) {
                HStack(spacing: 12) {
                    Image(nsImage: NSApp.applicationIconImage)
                        .resizable()
                        .frame(width: 40, height: 40)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(verbatim: "Clock").bold()
                        Text("Version \(AppUpdater.currentVersion)")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                    Button("What's new") { updater.showReleaseNotes() }
                        .buttonStyle(PanelButtonStyle())
                    Button("Check Now") { updater.checkForUpdates() }
                        .buttonStyle(PanelButtonStyle())
                        .disabled(!updater.isRunning)
                }
                .padding(.vertical, 8)

                SettingsRow("New versions") {
                    PanelSegments(
                        options: [
                            (.automatic, String(localized: "Install")),
                            (.notify, String(localized: "Notify me")),
                            (.manual, String(localized: "Don't check")),
                        ],
                        selection: $updater.mode
                    )
                    .disabled(!updater.isRunning)
                }
            }
        }
        .onAppear {
            launchAtLogin = LaunchAtLogin.isEnabled
            updater.refreshMode()
        }
        // The user may have changed it in System Settings in the meantime.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            launchAtLogin = LaunchAtLogin.isEnabled
        }
    }

    private var launchAtLoginBinding: Binding<Bool> {
        Binding(
            get: { launchAtLogin },
            set: { newValue in
                try? LaunchAtLogin.setEnabled(newValue)
                launchAtLogin = LaunchAtLogin.isEnabled
            }
        )
    }

    private func description(of mode: UpdateMode) -> LocalizedStringKey {
        switch mode {
        case .automatic: "Clock checks daily, installs updates in the background and restarts briefly when no window is open."
        case .notify: "Clock checks daily and shows a notice in the menu bar panel."
        case .manual: "Clock only looks for updates when you ask it to."
        }
    }
}
