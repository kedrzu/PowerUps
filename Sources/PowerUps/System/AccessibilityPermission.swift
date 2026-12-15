import AppKit
import ApplicationServices
import Foundation

/// The Accessibility grant, and the few things one can honestly do about it.
///
/// There is no notification for a grant and none for a revocation, so every
/// caller here polls. That is not a shortcut; the system offers nothing else.
@MainActor
enum AccessibilityPermission {

    /// Cheap, in-process, and does **not** prompt. Safe to call on every tick.
    static var isTrusted: Bool { AXIsProcessTrusted() }

    /// Shows the system alert, once.
    ///
    /// Only ever called when the user asks for the grant: switching a power-up on,
    /// or the "grant" action. The alert appears at most once per app identity and
    /// does not come back, so spending it at launch — before anyone has asked for
    /// anything — wastes the one chance to ask in a context that explains itself.
    /// Spent or not, the call puts the app on the Accessibility list.
    @discardableResult
    static func prompt() -> Bool {
        // The literal rather than `kAXTrustedCheckOptionPrompt`: the SDK
        // declares that constant as a mutable global, which Swift 6 will not let
        // anyone read across actors. Its value is documented and fixed.
        return AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
    }

    /// Removes this app's row from the Accessibility list, the terminal's version
    /// of "−" in System Settings. For a grant TCC reports but the window server
    /// refuses: it was stored for an older signature, and `prompt()` cannot
    /// replace a row TCC already counts as granted. Best effort: when it fails,
    /// the user still lands in System Settings and removes the row by hand.
    static func resetGrant() {
        guard let bundleID = Bundle.main.bundleIdentifier else { return }
        let tccutil = Process()
        tccutil.executableURL = URL(fileURLWithPath: "/usr/bin/tccutil")
        tccutil.arguments = ["reset", "Accessibility", bundleID]
        do {
            try tccutil.run()
            tccutil.waitUntilExit()
        } catch {
            return
        }
    }

    /// For the user who dismissed the system alert and now has nowhere to go.
    static func openSystemSettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")
        else { return }
        NSWorkspace.shared.open(url)
    }
}

/// Watches for the grant arriving after a prompt, then stops.
///
/// Bounded lifetime by construction: the first `true` ends it, as does letting
/// go of the object. A half-second beat is imperceptible next to walking to
/// System Settings and back.
@MainActor
final class AccessibilityGrantWatcher {

    private var timer: Timer?
    private let onGranted: () -> Void

    init(onGranted: @escaping () -> Void) {
        self.onGranted = onGranted
    }

    // No `deinit` cleanup: a nonisolated deinit may not touch a `Timer`, and a
    // timer outliving its watcher would keep firing against a dead `weak self`
    // for the rest of the session. Every owner stops it explicitly instead.
    func start() {
        guard timer == nil else { return }
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                guard AccessibilityPermission.isTrusted else { return }
                self.stop()
                self.onGranted()
            }
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }
}
