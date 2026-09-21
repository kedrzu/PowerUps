import CoreGraphics
import Foundation

/// Whether Mission Control is on screen right now.
///
/// macOS exposes no API for this. What it does expose, through the ordinary
/// window list, is the backdrop Mission Control draws itself on — a window at a
/// layer nothing else uses. Measured on macOS 26.6.2 with Mission Control open:
/// the Dock owns one window at layer 18 covering the whole screen, and none at
/// all at that layer when it is closed.
///
/// **This is the one version-fragile fact in PowerUps and it lives only here.**
/// On macOS 27 the surface moved from the Dock to WindowManager (layer 19), so
/// both generations are tested as an OR. Matching is by *pid*: `kCGWindowOwnerName`
/// is localised — on this very machine the Dock's siblings report as "Tapeta"
/// and "Centrum sterowania" — so a name comparison silently stops working the
/// moment the system is not in English.
enum MissionControlSurface {

    /// macOS ≤ 26: the Dock draws the exposé backdrop.
    static let dockExposeLayer = 18
    /// macOS 27+: WindowManager draws it, one per display.
    static let windowManagerExposeLayer = 19

    static func isPresent(in windows: [[String: Any]],
                          dockPID: pid_t?,
                          windowManagerPID: pid_t?) -> Bool {
        windows.contains { entry in
            guard let pid = entry.pid(kCGWindowOwnerPID),
                  let layer = entry.int(kCGWindowLayer) else { return false }
            if let dockPID, pid == dockPID, layer == dockExposeLayer { return true }
            if let windowManagerPID, pid == windowManagerPID, layer == windowManagerExposeLayer { return true }
            return false
        }
    }

    /// Everything on a non-zero layer, as `owner(pid)@layer:WxH`.
    ///
    /// A tripwire, not a feature: if a future macOS moves the backdrop again,
    /// one line of this in the log is enough to re-pin the constants above
    /// without a debug build.
    static func layerDiagnostic(in windows: [[String: Any]]) -> String {
        windows.compactMap { entry -> String? in
            guard let layer = entry.int(kCGWindowLayer), layer != 0 else { return nil }
            let name = entry.string(kCGWindowOwnerName) ?? "?"
            let pid = entry.int(kCGWindowOwnerPID) ?? -1
            var size = "?"
            if let rect = entry.rect(kCGWindowBounds) {
                size = "\(Int(rect.width))x\(Int(rect.height))"
            }
            return "\(name)(\(pid))@\(layer):\(size)"
        }
        .joined(separator: " ")
    }
}
