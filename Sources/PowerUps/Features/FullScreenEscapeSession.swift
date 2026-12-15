import AppKit
import CoreGraphics
import Foundation
import os

/// Watches Escape and puts back a window that it sent out of native full screen.
///
/// It reacts after the fact instead of intercepting the key, and that is the
/// design, not a compromise. AppKit exits full screen on Escape only when no
/// view in the window handled the key first — and nothing outside the app can
/// know that before the key is delivered. Measured: TextEdit leaves full screen
/// with its text view focused, Terminal stays with the same focused role. A tap
/// that swallowed Escape on a guess would sooner or later eat one that was
/// meant to close a sheet, a find bar or a web dialog. Here the Escape always
/// arrives; the cost is the window's round trip out of full screen and back.
///
/// The key monitor is NSEvent's global monitor — listen-only by construction.
/// It cannot drop or delay a key, so there is no event tap on the keyboard
/// path to time out, and nothing this class does can slow typing.
@MainActor
final class FullScreenEscapeSession {

    /// How long after a Space change or an app switch the focused window is
    /// read. Full-screen transitions take ~0.7 s; a read in the middle of one
    /// answers with whatever the animation happens to be showing.
    private static let settleDelay: TimeInterval = 0.8

    private struct FullScreenWindow {
        let pid: pid_t
        let windowID: CGWindowID
    }

    private let log = Logger(subsystem: "dev.kedrzu.PowerUps", category: "fullScreenEscape")
    private let ownPID = ProcessInfo.processInfo.processIdentifier

    private var monitor: Any?
    private var observers: [NSObjectProtocol] = []
    private var watch: Task<Void, Never>?
    private var engineApps: [URL: Bool] = [:]

    /// The frontmost app's focused window, when it is in full screen. Read before
    /// the Escape, because a read after it is answered too late (see
    /// `EscapeExitWatch`). `nil` means windowed or not known yet, and an Escape
    /// then does nothing at all.
    private var fullScreenWindow: FullScreenWindow?
    private var refresh: Task<Void, Never>?

    var isRunning: Bool { monitor != nil }

    func start() {
        guard monitor == nil else { return }
        AXWindowCloser.configureMessagingTimeout()

        monitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] event in
            // Scalars only across the hop: `NSEvent` is not `Sendable`.
            let keyCode = event.keyCode
            let modifiers = CGEventFlags(rawValue: UInt64(event.modifierFlags.rawValue))
            let isRepeat = event.isARepeat
            MainActor.assumeIsolated {
                self?.keyDown(keyCode: keyCode, modifiers: modifiers, isRepeat: isRepeat)
            }
        }

        // Entering or leaving full screen is a Space change; so is switching to
        // an app whose window lives on its own Space. Between those, the focused
        // window's full-screen state cannot change.
        let center = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.activeSpaceDidChangeNotification, NSWorkspace.didActivateApplicationNotification] {
            observers.append(
                center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                    MainActor.assumeIsolated { self?.focusMayHaveChanged() }
                })
        }
        focusMayHaveChanged()
        log.notice("PowerUp włączony")
    }

    func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        for observer in observers { NSWorkspace.shared.notificationCenter.removeObserver(observer) }
        observers = []
        refresh?.cancel()
        refresh = nil
        watch?.cancel()
        watch = nil
        fullScreenWindow = nil
        log.notice("PowerUp wyłączony")
    }

    // MARK: Which window is in full screen

    /// Forgets at once and re-reads after the transition settles. An Escape in
    /// between does nothing, which is the safe side: a stale "full screen" is
    /// how a window the user just took out by hand would be pulled back in.
    private func focusMayHaveChanged() {
        fullScreenWindow = nil
        refresh?.cancel()
        refresh = Task { [weak self] in
            try? await Task.sleep(for: .seconds(Self.settleDelay))
            guard !Task.isCancelled, let self else { return }
            guard let app = NSWorkspace.shared.frontmostApplication, app.processIdentifier != self.ownPID
            else { return }
            let pid = app.processIdentifier
            let reading = await Task.detached { AXFullScreenWindow.read(pid: pid, windowID: nil) }.value
            guard !Task.isCancelled else { return }
            if let reading, reading.isFullScreen {
                self.fullScreenWindow = FullScreenWindow(pid: pid, windowID: reading.windowID)
            }
        }
    }

    // MARK: Escape

    private func keyDown(keyCode: UInt16, modifiers: CGEventFlags, isRepeat: Bool) {
        guard EscapeKey.isPlainPress(keyCode: keyCode, modifiers: modifiers, isRepeat: isRepeat) else { return }
        // One at a time. An Escape pressed while a window is on its way back
        // must not start a second watch on the same window.
        guard watch == nil else { return }
        guard let app = NSWorkspace.shared.frontmostApplication,
            let window = fullScreenWindow, window.pid == app.processIdentifier
        else { return }

        let name = app.bundleIdentifier ?? app.localizedName ?? "pid \(window.pid)"
        if let bundleURL = app.bundleURL, usesWebEngine(bundleURL) {
            log.debug("\(name, privacy: .public): Esc w pełnym ekranie, silnik przeglądarki — pomijam")
            return
        }

        watch = Task { [weak self] in
            await self?.follow(window, name: name)
            self?.watch = nil
        }
    }

    private func usesWebEngine(_ bundleURL: URL) -> Bool {
        if let known = engineApps[bundleURL] { return known }
        let verdict = WebEngineInspector.usesWebEngine(bundleURL: bundleURL)
        engineApps[bundleURL] = verdict
        return verdict
    }

    /// Runs the `EscapeExitWatch` reducer against live readings. Every AX call
    /// goes to a detached task: it blocks until the target app answers, and the
    /// target app is busy animating exactly when this runs.
    private func follow(_ window: FullScreenWindow, name: String) async {
        let clock = ContinuousClock()
        let pressed = clock.now
        let pid = window.pid
        let windowID = window.windowID
        var state = EscapeExitWatch(windowID: windowID)
        var announced = false

        while !Task.isCancelled {
            let reading = await Task.detached { AXFullScreenWindow.read(pid: pid, windowID: windowID) }.value
            let elapsed = (clock.now - pressed) / .seconds(1)

            switch state.observe(reading, at: elapsed) {
            case .poll(let after):
                try? await Task.sleep(for: .seconds(after))

            case .restore:
                // The user may have moved on mid-bounce. Pulling a window back
                // into full screen would then drag them across Spaces.
                guard NSWorkspace.shared.frontmostApplication?.processIdentifier == pid else {
                    log.notice(
                        "\(name, privacy: .public) #\(windowID, privacy: .public): aplikacja w tle, nie przywracam")
                    return
                }
                if !announced {
                    announced = true
                    log.notice(
                        """
                        \(name, privacy: .public) #\(windowID, privacy: .public): \
                        Esc wyprowadził okno z pełnego ekranu po \(Int(elapsed * 1000)) ms, przywracam
                        """)
                }
                _ = await Task.detached { AXFullScreenWindow.enterFullScreen(pid: pid, windowID: windowID) }.value
                try? await Task.sleep(for: .seconds(EscapeExitWatch.restoreRetryInterval))

            case .finish(let outcome):
                let message = "\(name) #\(windowID): \(outcome.rawValue) po \(Int(elapsed * 1000)) ms"
                switch outcome {
                case .restored, .gaveUp:
                    log.notice("\(message, privacy: .public)")
                case .stayedFullScreen, .windowGone:
                    log.debug("\(message, privacy: .public)")
                }
                return
            }
        }
    }
}
