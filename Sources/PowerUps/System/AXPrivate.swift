import ApplicationServices
import CoreGraphics
import Foundation

/// The only private API in PowerUps, kept in the only file allowed to hold one.
///
/// `_AXUIElementGetWindow` is the sole bridge between the two window worlds:
/// `CGWindowListCopyWindowInfo` speaks `CGWindowID`, the Accessibility API speaks
/// `AXUIElement`, and nothing public connects them. It has been present since
/// 10.10 and alt-tab, yabai, Hammerspoon and DockDoor all ship on it.
///
/// Looked up with `dlsym` rather than bound with `@_silgen_name` on purpose.
/// A link-time binding to a symbol Apple removes does not degrade — the app
/// fails to launch with a dyld error. This way a missing symbol is a `nil`, the
/// power-up reports itself unavailable, and the rest of PowerUps still runs.
enum AXPrivate {

    private typealias GetWindowFn =
        @convention(c) (AXUIElement, UnsafeMutablePointer<CGWindowID>) -> AXError

    /// `RTLD_DEFAULT` is `(void *)-2` on Darwin: search every loaded image.
    private static let getWindow: GetWindowFn? = {
        guard let handle = UnsafeMutableRawPointer(bitPattern: -2),
            let symbol = dlsym(handle, "_AXUIElementGetWindow")
        else { return nil }
        return unsafeBitCast(symbol, to: GetWindowFn.self)
    }()

    /// Whether the bridge exists at all on this system.
    static var isAvailable: Bool { getWindow != nil }

    static func windowID(of element: AXUIElement) -> CGWindowID? {
        guard let getWindow else { return nil }
        var id = CGWindowID(0)
        guard getWindow(element, &id) == .success, id != 0 else { return nil }
        return id
    }
}
