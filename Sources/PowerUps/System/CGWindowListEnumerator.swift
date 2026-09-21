import AppKit
import CoreGraphics
import Foundation

/// The real window server, behind `WindowEnumerating`.
///
/// One `CGWindowListCopyWindowInfo` round trip plus a linear scan. Notably this
/// is *not* Accessibility IPC: it does not block on another application's run
/// loop, which is what makes it safe to call eight times a second.
@MainActor
final class CGWindowListEnumerator: WindowEnumerating {

    func onScreenWindows() -> [[String: Any]] {
        CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
    }

    /// Resolved on every tick rather than cached: a `killall Dock` hands the
    /// Dock a new pid, and a cached one would blind Mission Control detection
    /// until the next launch.
    func pid(forBundleIdentifier identifier: String) -> pid_t? {
        NSRunningApplication.runningApplications(withBundleIdentifier: identifier)
            .first?
            .processIdentifier
    }

    func displayBounds() -> [CGRect] {
        var count: UInt32 = 0
        guard CGGetActiveDisplayList(0, nil, &count) == .success, count > 0 else { return [] }
        var ids = [CGDirectDisplayID](repeating: 0, count: Int(count))
        guard CGGetActiveDisplayList(count, &ids, &count) == .success else { return [] }
        return ids.prefix(Int(count)).map(CGDisplayBounds)
    }
}

enum SystemBundleIdentifier {
    static let dock = "com.apple.dock"
    static let windowManager = "com.apple.WindowManager"
}
