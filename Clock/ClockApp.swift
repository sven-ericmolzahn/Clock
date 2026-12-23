import SwiftUI

@main
struct ClockApp: App {
    @NSApplicationDelegateAdaptor private var appDelegate: AppDelegate

    private var appState: AppState { appDelegate.appState }

    var body: some Scene {
        MenuBarExtra {
            MenuBarPanel()
                .environment(appState)
        } label: {
            Text(appState.menuBarText)
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView()
                .environment(appState)
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    let appState = AppState()

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Debug builds (and the test host) must not replace themselves with the
        // released app or register a build folder as a login item.
        #if !DEBUG
        appState.updater.noteLaunch()
        appState.updater.start()
        // After launch has finished, so the menu bar item is already visible.
        Task { LaunchAtLogin.askIfNeeded() }
        #endif
    }
}
