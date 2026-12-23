import AppKit
import Observation
import Sparkle

/// How Clock keeps itself up to date (Settings → General → Updates).
enum UpdateMode: CaseIterable, Hashable {
    /// Only when the user clicks the update button.
    case manual
    /// Check daily and show a banner in the panel; the user installs.
    case notify
    /// Check daily, download in the background and install without asking.
    case automatic

    init(checks: Bool, downloads: Bool) {
        self = !checks ? .manual : (downloads ? .automatic : .notify)
    }

    var checksAutomatically: Bool { self != .manual }
    var downloadsAutomatically: Bool { self == .automatic }
}

/// Wraps Sparkle: scheduled and manual update checks, download, signature
/// verification, installation and relaunch. The feed URL and public signing key
/// are in `Clock-Info.plist`; the release workflow publishes the signed feed.
@Observable
final class AppUpdater: NSObject {
    /// Version of an update found in the background, shown as a banner in the panel.
    private(set) var availableVersion: String?

    /// Set after an update until the user has seen the note about it. Updates that
    /// install in the background would otherwise go unnoticed.
    private(set) var updatedToVersion: String?

    static let currentVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "–"

    /// False in debug builds and tests, where Sparkle is never started.
    private(set) var isRunning = false

    /// Sparkle persists the choice in the user defaults; this mirrors it for the UI.
    var mode: UpdateMode = .notify {
        didSet {
            guard mode != oldValue, let updater = controller?.updater else { return }
            updater.automaticallyChecksForUpdates = mode.checksAutomatically
            updater.automaticallyDownloadsUpdates = mode.downloadsAutomatically
        }
    }

    @ObservationIgnored private var controller: SPUStandardUpdaterController?
    @ObservationIgnored private var installTask: Task<Void, Never>?

    /// Starts Sparkle and its daily schedule. Call once after launch.
    func start() {
        guard controller == nil else { return }
        let controller = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: self, userDriverDelegate: self)
        self.controller = controller
        refreshMode()
        isRunning = true
    }

    /// Sparkle's update dialog has its own "install automatically" checkbox, so
    /// the stored choice can change without going through `mode`.
    func refreshMode() {
        guard let updater = controller?.updater else { return }
        mode = UpdateMode(checks: updater.automaticallyChecksForUpdates, downloads: updater.automaticallyDownloadsUpdates)
    }

    /// Checks now, or brings an update that was already found into focus.
    /// Sparkle shows the result, including "up to date" and errors.
    func checkForUpdates() {
        guard let controller else { return }
        NSApp.activate()
        controller.checkForUpdates(nil)
    }

    // MARK: - Release notes

    private static let lastVersionKey = "lastLaunchedVersion"

    /// Remembers which version is running and notices when it is a new one.
    func noteLaunch(of version: String = AppUpdater.currentVersion, defaults: UserDefaults = .standard) {
        let previous = defaults.string(forKey: Self.lastVersionKey)
        defaults.set(version, forKey: Self.lastVersionKey)
        // Versions before 2.0 didn't leave a trace, but their settings are there.
        let isUpdate = previous.map { $0.compare(version, options: .numeric) == .orderedAscending } ?? LaunchAtLogin.isConfigured(defaults)
        updatedToVersion = isUpdate ? version : nil
    }

    func showReleaseNotes() {
        updatedToVersion = nil
        NSWorkspace.shared.open(Self.releaseNotesURL(for: Self.currentVersion))
    }

    func dismissUpdateNote() {
        updatedToVersion = nil
    }

    static func releaseNotesURL(for version: String) -> URL {
        URL(string: "https://github.com/sven-ericmolzahn/Clock/releases/tag/v\(version)")!
    }

    /// True while the panel, the settings or a dialog is open.
    private var isInUse: Bool {
        NSApp.windows.contains { $0.isVisible && $0.canBecomeKey }
    }
}

extension AppUpdater: SPUUpdaterDelegate {
    /// In automatic mode Sparkle would wait for the app to quit, which a menu bar
    /// app rarely does. Install (and relaunch) as soon as no window is open.
    func updater(
        _ updater: SPUUpdater,
        willInstallUpdateOnQuit item: SUAppcastItem,
        immediateInstallationBlock immediateInstallHandler: @escaping () -> Void
    ) -> Bool {
        installTask?.cancel()
        installTask = Task { [weak self] in
            while let self, self.isInUse {
                try? await Task.sleep(for: .seconds(10))
                if Task.isCancelled { return }
            }
            guard !Task.isCancelled else { return }
            immediateInstallHandler()
        }
        return true
    }
}

extension AppUpdater: SPUStandardUserDriverDelegate {
    var supportsGentleScheduledUpdateReminders: Bool { true }

    /// Updates found in the background appear as a banner, not as a window that
    /// pops up over the user's work.
    func standardUserDriverShouldHandleShowingScheduledUpdate(_ update: SUAppcastItem, andInImmediateFocus immediateFocus: Bool) -> Bool {
        false
    }

    func standardUserDriverWillHandleShowingUpdate(_ handleShowingUpdate: Bool, forUpdate update: SUAppcastItem, state: SPUUserUpdateState) {
        if !handleShowingUpdate {
            availableVersion = update.displayVersionString
        }
    }

    func standardUserDriverWillFinishUpdateSession() {
        availableVersion = nil
        refreshMode()
    }
}
