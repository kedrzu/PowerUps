import ApplicationServices
import CoreGraphics
import Foundation

/// Reads and sets another app's window full-screen state.
///
/// Same rules as `AXWindowCloser`: every call is synchronous IPC that blocks
/// until the target app's run loop answers, so this is `nonisolated` and only
/// ever called off the main actor, with a pid and a window id in and plain
/// values out.
enum AXFullScreenWindow {

    /// The app's focused window when `windowID` is `nil`, otherwise that window.
    static func read(pid: pid_t, windowID: CGWindowID?) -> FullScreenReading? {
        let app = AXUIElementCreateApplication(pid)
        let window: AXUIElement
        if let windowID {
            guard let match = AXWindowCloser.axWindow(in: app, matching: windowID) else { return nil }
            window = match
        } else {
            var value: CFTypeRef?
            guard AXUIElementCopyAttributeValue(app, kAXFocusedWindowAttribute as CFString, &value) == .success,
                let value, CFGetTypeID(value) == AXUIElementGetTypeID()
            else { return nil }
            window = unsafeDowncast(value, to: AXUIElement.self)
        }
        guard let id = AXPrivate.windowID(of: window) else { return nil }
        return FullScreenReading(windowID: id, isFullScreen: AXWindowCloser.isFullScreen(window))
    }

    /// Asks the app to put the window into native full screen — the same request
    /// the green button makes. The app may refuse it silently (mid-animation), so
    /// the result says only whether the request was delivered.
    @discardableResult
    static func enterFullScreen(pid: pid_t, windowID: CGWindowID) -> Bool {
        let app = AXUIElementCreateApplication(pid)
        guard let window = AXWindowCloser.axWindow(in: app, matching: windowID) else { return false }
        return AXUIElementSetAttributeValue(window, "AXFullScreen" as CFString, kCFBooleanTrue) == .success
    }
}
