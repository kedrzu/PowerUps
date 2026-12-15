import AppKit
import Foundation

/// The composition root. Everything is constructed here and nowhere else, which
/// is what lets `Core` stay free of AppKit and testable with fakes.
@MainActor
final class AppEnvironment {

    /// How often the Accessibility grant is re-read. There is no notification
    /// for it in either direction, so this poll is the only way the app learns
    /// that the user just granted — or just revoked — what it needs.
    private static let permissionPollInterval: TimeInterval = 2

    private let windows = CGWindowListEnumerator()
    private let store = UserDefaultsPowerUpStore()
    private let registry: PowerUpRegistry
    private let missionControl: MissionControlCloseWindowPowerUp
    private let fullScreenEscape = FullScreenEscapePowerUp()

    private let menuBar = MenuBarController()
    private let model = PowerUpsViewModel()
    private var settingsWindow: SettingsWindowController?

    private var permissionTimer: Timer?
    private var grantWatcher: AccessibilityGrantWatcher?
    private var lastTrusted: Bool?

    init() {
        registry = PowerUpRegistry(store: store)
        missionControl = MissionControlCloseWindowPowerUp(windows: windows)
        registry.register(missionControl)
        registry.register(fullScreenEscape)
        missionControl.onAvailabilityChanged = { [weak self] in self?.permissionMayHaveChanged() }
        wire()
    }

    private func wire() {
        menuBar.onToggle = { [weak self] id, enabled in self?.setEnabled(enabled, for: id) }
        menuBar.onGrantAccessibility = { [weak self] in self?.requestAccessibility() }
        menuBar.onRequestSettings = { [weak self] in self?.showSettings() }
        menuBar.onRequestQuit = { NSApp.terminate(nil) }
        menuBar.onWillOpenMenu = { [weak self] in self?.refresh() }

        model.onToggle = { [weak self] id, enabled in self?.setEnabled(enabled, for: id) }
        model.onGrantAccessibility = { [weak self] in self?.requestAccessibility() }
        model.onLaunchAtLoginChanged = { [weak self] enabled in
            LoginItem.setEnabled(enabled)
            self?.refresh()
        }
    }

    func start() {
        registry.reconcile()
        menuBar.setVisible(true)
        refresh()
        startPermissionPoll()

        // Nothing in this app has a visible surface of its own, so a first
        // launch that only puts a glyph in the menu bar looks like nothing
        // happened. One window, once.
        if !UserDefaults.standard.bool(forKey: "hasLaunchedBefore") {
            UserDefaults.standard.set(true, forKey: "hasLaunchedBefore")
            showSettings()
        }
    }

    func stop() {
        permissionTimer?.invalidate()
        permissionTimer = nil
        grantWatcher?.stop()
        for id in registry.order where registry.isRunning(id) {
            registry.powerUp(id)?.deactivate()
        }
    }

    // MARK: Switching

    private func setEnabled(_ enabled: Bool, for id: PowerUpID) {
        // Asked for at the moment it is asked for, and never before. The system
        // alert appears once per app identity and does not come back, so it is
        // spent here — where the user has just said what they want it for — and
        // not at launch.
        if enabled, registry.availability(id) == .missingPermission(.accessibility) {
            AccessibilityPermission.prompt()
            watchForGrant()
        }

        // Recorded either way. The switch means "the user wants this on"; whether
        // it *runs* is `reconcile()`'s business, so a grant arriving later starts
        // it without a second trip to the menu.
        registry.setEnabled(enabled, for: id)
        refresh()
    }

    /// The menu's and the Settings window's "grant" action. Opening System Settings
    /// alone leaves the user hunting for the app with "+": the prompt is what puts
    /// PowerUps on the Accessibility list, so Settings opens on a row that only
    /// needs switching on. A grant that is not honoured (an older signature's) is
    /// dropped first, or the list would keep showing the dead row as allowed.
    private func requestAccessibility() {
        if model.accessibility == .notEffective {
            AccessibilityPermission.resetGrant()
        }
        AccessibilityPermission.prompt()
        watchForGrant()
        AccessibilityPermission.openSystemSettings()
    }

    private func watchForGrant() {
        // Stopped before it is replaced: the watcher has no deinit cleanup,
        // so an orphan would tick on unattended.
        grantWatcher?.stop()
        let watcher = AccessibilityGrantWatcher { [weak self] in self?.permissionMayHaveChanged() }
        watcher.start()
        grantWatcher = watcher
    }

    private func permissionMayHaveChanged() {
        registry.reconcile()
        refresh()
    }

    private func startPermissionPoll() {
        guard permissionTimer == nil else { return }
        let timer = Timer(timeInterval: Self.permissionPollInterval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                let trusted = AccessibilityPermission.isTrusted
                guard trusted != self.lastTrusted else { return }
                self.lastTrusted = trusted
                self.permissionMayHaveChanged()
            }
        }
        timer.tolerance = Self.permissionPollInterval / 4
        RunLoop.main.add(timer, forMode: .common)
        permissionTimer = timer
        lastTrusted = AccessibilityPermission.isTrusted
    }

    // MARK: Display

    private func refresh() {
        let rows = registry.order.compactMap { id -> PowerUpRow? in
            guard let powerUp = registry.powerUp(id) else { return nil }
            return PowerUpRow(
                id: id,
                title: powerUp.title,
                summary: powerUp.summary,
                isEnabled: registry.isEnabled(id),
                availability: powerUp.availability)
        }
        model.rows = rows
        model.accessibility = AccessibilityStatus.from(
            isTrusted: AccessibilityPermission.isTrusted,
            availabilities: rows.map(\.availability))
        model.launchAtLogin = LoginItem.isEnabled
        menuBar.apply(rows: rows)
    }

    private func showSettings() {
        if settingsWindow == nil {
            settingsWindow = SettingsWindowController(model: model)
        }
        refresh()
        settingsWindow?.present()
    }
}
