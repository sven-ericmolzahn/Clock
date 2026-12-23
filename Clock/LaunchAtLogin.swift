import AppKit
import ServiceManagement

/// Start at login via `SMAppService`, plus the one-time question for new users.
enum LaunchAtLogin {
    private static let askedKey = "launchAtLoginAsked"

    /// Keys an earlier version writes once the app has been configured.
    private static let configurationKeys = ["worldClocks", "menuBarFormat", "worldClockFormat", "sprintEnabled", "showSeconds", "worldClocksFirst"]

    static var isEnabled: Bool { SMAppService.mainApp.status == .enabled }

    /// Registered, but switched off by the user in System Settings → Login Items.
    static var needsApproval: Bool { SMAppService.mainApp.status == .requiresApproval }

    static func setEnabled(_ enabled: Bool) throws {
        if enabled {
            try SMAppService.mainApp.register()
        } else {
            try SMAppService.mainApp.unregister()
        }
    }

    /// Ask only new users, once, and only when running from a permanent location:
    /// registering a copy on the disk image would break as soon as it is ejected.
    static func shouldAsk(defaults: UserDefaults, isEnabled: Bool, bundlePath: String) -> Bool {
        guard !defaults.bool(forKey: askedKey), !isEnabled else { return false }
        guard !bundlePath.hasPrefix("/Volumes/"), !bundlePath.contains("/AppTranslocation/") else { return false }
        return !isConfigured(defaults)
    }

    /// Whether the app has been used and set up before.
    static func isConfigured(_ defaults: UserDefaults) -> Bool {
        configurationKeys.contains { defaults.object(forKey: $0) != nil }
    }

    static func askIfNeeded(defaults: UserDefaults = .standard) {
        guard shouldAsk(defaults: defaults, isEnabled: isEnabled, bundlePath: Bundle.main.bundlePath) else { return }
        defaults.set(true, forKey: askedKey)

        let alert = NSAlert()
        alert.messageText = String(localized: "Start Clock when you log in?")
        alert.informativeText = String(localized: "Clock lives in your menu bar. You can change this at any time in Settings.")
        alert.addButton(withTitle: String(localized: "Start at Login"))
        alert.addButton(withTitle: String(localized: "Not Now"))
        NSApp.activate()
        guard alert.runModal() == .alertFirstButtonReturn else { return }

        do {
            try setEnabled(true)
        } catch {
            NSAlert(error: error).runModal()
        }
    }
}
