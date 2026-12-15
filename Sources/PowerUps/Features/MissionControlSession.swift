import CoreGraphics
import Foundation
import os

/// The feature's spine: one poll, one cache, one click router.
///
/// A single 120 ms tick does both jobs — deciding whether Mission Control is on
/// screen and refreshing the frames a click will be tested against — from one
/// `CGWindowListCopyWindowInfo` call. Keeping them on the same beat is not just
/// thrift: it means the cache can never be older than the reading that says the
/// session is live.
@MainActor
final class MissionControlSession {

    /// Eight readings a second. Fast enough that the tap is armed before a
    /// three-finger swipe finishes settling, cheap enough to leave running.
    private static let pollInterval: TimeInterval = 0.12

    private let windows: any WindowEnumerating
    private let tap = MiddleClickTap()
    private let log = Logger(subsystem: "dev.kedrzu.PowerUps", category: "missionControl")

    private var lifecycle = SessionLifecycle()
    private var timer: Timer?

    private var thumbnails: [ThumbnailInfo] = []
    private var surfacePresent = false
    private var swallowedDown = false
    private var everHadThumbnails = false

    /// Raised when the event tap refuses to install: either the Accessibility
    /// grant went away underneath us, or it is still listed but no longer
    /// honoured (see `AccessibilityGrant`).
    var onTapRefused: (() -> Void)?
    /// Raised every time the event tap installs, which proves the grant works.
    var onTapInstalled: (() -> Void)?

    init(windows: any WindowEnumerating) {
        self.windows = windows
    }

    var isRunning: Bool { timer != nil }

    func start() {
        guard timer == nil else { return }
        AXWindowCloser.configureMessagingTimeout()

        let timer = Timer(timeInterval: Self.pollInterval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        timer.tolerance = Self.pollInterval / 4
        // `.common`, so the poll keeps running while a menu of ours is tracking.
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer

        log.notice("PowerUp włączony")
        tick()
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        tap.stop()
        lifecycle.reset()
        thumbnails = []
        surfacePresent = false
        swallowedDown = false
        log.notice("PowerUp wyłączony")
    }

    // MARK: The tick

    private func tick() {
        let entries = windows.onScreenWindows()
        let dockPID = windows.pid(forBundleIdentifier: SystemBundleIdentifier.dock)
        let windowManagerPID = windows.pid(forBundleIdentifier: SystemBundleIdentifier.windowManager)

        surfacePresent = MissionControlSurface.isPresent(
            in: entries,
            dockPID: dockPID,
            windowManagerPID: windowManagerPID)

        switch lifecycle.tick(surfacePresent: surfacePresent) {
        case .begin:
            everHadThumbnails = false
            // Captured at the one moment it is worth capturing. If a future
            // macOS moves the backdrop again, this single line is enough to
            // re-pin `MissionControlSurface` from a log, without a debug build.
            log.debug("warstwy: \(MissionControlSurface.layerDiagnostic(in: entries), privacy: .public)")
            beginSession()
        case .end:
            endSession()
        case .none:
            break
        }

        guard lifecycle.isActive else {
            thumbnails = []
            return
        }

        var excluded: Set<pid_t> = []
        if let dockPID { excluded.insert(dockPID) }
        if let windowManagerPID { excluded.insert(windowManagerPID) }

        thumbnails = .actionable(
            from: entries,
            excludingPIDs: excluded,
            displays: windows.displayBounds())
        if !thumbnails.isEmpty { everHadThumbnails = true }
    }

    private func beginSession() {
        let started = tap.start(
            handlers: MiddleClickTap.Handlers(
                onMiddleDown: { [weak self] point in self?.handleMiddleDown(at: point) ?? true },
                onMiddleUp: { [weak self] point in self?.handleMiddleUp(at: point) ?? true }
            ))

        guard started else {
            // `CGEvent.tapCreate` returning nil is never transient: either the
            // grant is gone, or TCC lists it but the window server no longer
            // honours it (a revoked or replaced signing certificate).
            let trusted = AccessibilityPermission.isTrusted
            log.error(
                "nie udało się założyć event tapa (AXIsProcessTrusted: \(trusted, privacy: .public))")
            onTapRefused?()
            return
        }
        onTapInstalled?()
        log.notice("Mission Control otwarte, tap założony")
    }

    private func endSession() {
        tap.stop()
        thumbnails = []
        swallowedDown = false
        if !everHadThumbnails {
            // The fingerprint matched but the grid was always empty — either a
            // desktop-only exposé, or the layer constant is right for the wrong
            // reason. Worth a line; not worth an alert.
            log.notice("Mission Control zamknięte — ani jednej miniatury przez całą sesję")
        } else {
            log.notice("Mission Control zamknięte, tap zdjęty")
        }
    }

    // MARK: Clicks

    /// Runs inside the event tap callback. Arithmetic over a cached array and
    /// nothing else — one Accessibility round trip on this path and the system
    /// would disable the tap for running long.
    private func handleMiddleDown(at point: CGPoint) -> Bool {
        // The session outlives the backdrop by five ticks so a swipe cannot kill
        // it. During that grace the user is middle-clicking something else
        // entirely, and it is not ours to take.
        guard surfacePresent else { return true }

        guard let hit = thumbnails.frontmost(containing: point) else {
            // A miss is swallowed too. Letting it through would hand Mission
            // Control a click on its own backdrop, which dismisses it — and the
            // user asked to close a window, not to leave.
            swallowedDown = true
            return false
        }

        swallowedDown = true
        // Cleared, not time-gated.
        //
        // Measured on macOS 26.6.2: Mission Control does **not** re-tile after a
        // window closes. The window really does leave the window list within a
        // second, but the surviving tiles keep their frames to the pixel —
        // identical at 1 s and at 3 s, and a `com.apple.dock.windowdrag` nudge
        // does not move them either. So there is no stale-frame hazard to wait
        // out, and a wall-clock guard here only made closing several windows in
        // a row feel dead. Emptying the cache is enough: clicks are misses until
        // the next 120 ms tick repopulates it from the window list.
        thumbnails = []

        let windowID = hit.windowID
        let ownerPID = hit.ownerPID
        let ownerName = hit.ownerName
        let log = log

        // Off the main actor, and after the verdict has been returned. Every
        // call in `AXWindowCloser` blocks until the target app's run loop
        // answers; doing that here is how a tap earns `tapDisabledByTimeout`.
        Task.detached(priority: .userInitiated) {
            let outcome = AXWindowCloser.close(windowID: windowID, ownerPID: ownerPID)
            log.notice(
                """
                zamykanie #\(windowID, privacy: .public) \
                \(ownerName, privacy: .public)(\(ownerPID, privacy: .public)): \
                \(outcome.rawValue, privacy: .public)
                """)
        }

        return false
    }

    /// Swallowed as a matched pair. A swallowed down with a delivered up leaves
    /// an unbalanced event, and plenty of apps handle that badly.
    private func handleMiddleUp(at point: CGPoint) -> Bool {
        defer { swallowedDown = false }
        return !swallowedDown
    }
}
