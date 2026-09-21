import ApplicationServices
import CoreGraphics
import Foundation

/// Presses a window's close button, from outside the app that owns it.
///
/// Every call in here is synchronous IPC that blocks until the *target* app's
/// run loop answers, so this type is `nonisolated` by design and is always
/// invoked off the main actor. Nothing non-`Sendable` crosses in: the caller
/// hands over a window id and a pid, and the `AXUIElement`s are made here.
enum AXWindowCloser {

    enum Outcome: String, Sendable {
        case closed
        /// The window exists but exposes no close button — a panel, a HUD, some
        /// Electron and Java windows.
        case noCloseButton
        /// Full-screen windows live in the Spaces strip, not the grid.
        case fullScreen
        /// The owning app did not answer, or no longer has that window.
        case notFound
    }

    /// One second, process-wide.
    ///
    /// Must be set on the *system-wide* element: that, and only that, applies to
    /// the whole process. A timeout set on an application element binds to that
    /// one reference and does not propagate to elements copied out of it. The
    /// system default is over a second, which is long enough to be felt as a
    /// beachball when the target app is busy launching.
    static func configureMessagingTimeout() {
        AXUIElementSetMessagingTimeout(AXUIElementCreateSystemWide(), 1.0)
    }

    static func close(windowID: CGWindowID, ownerPID: pid_t) -> Outcome {
        let app = AXUIElementCreateApplication(ownerPID)
        guard let window = axWindow(in: app, matching: windowID) else { return .notFound }
        guard !isFullScreen(window) else { return .fullScreen }

        var button: CFTypeRef?
        guard AXUIElementCopyAttributeValue(window, kAXCloseButtonAttribute as CFString, &button) == .success,
              let button,
              // CF casts are unchecked. Some apps answer this attribute with
              // something that is not an element at all, and a bare `as!` there
              // is a crash rather than a failure.
              CFGetTypeID(button) == AXUIElementGetTypeID()
        else { return .noCloseButton }

        // Deliberately no ⌘W fallback. Synthesising it means activating the app,
        // which tears down Mission Control, and in plenty of apps ⌘W closes a
        // tab or a document rather than the window. A no-op is the honest answer.
        let element = unsafeDowncast(button, to: AXUIElement.self)
        return AXUIElementPerformAction(element, kAXPressAction as CFString) == .success
            ? .closed
            : .noCloseButton
    }

    // MARK: Lookup

    private static func axWindow(in app: AXUIElement, matching windowID: CGWindowID) -> AXUIElement? {
        var value: CFTypeRef?
        let status = AXUIElementCopyAttributeValue(app, kAXWindowsAttribute as CFString, &value)

        if status == .success, let windows = value as? [AXUIElement] {
            if let match = windows.first(where: { AXPrivate.windowID(of: $0) == windowID }) {
                return match
            }
        }

        // Only worth a second round trip when the app answered "no such
        // attribute". If the first read *failed* — busy, wedged, mid-quit — a
        // second one just stacks another full messaging timeout on this thread.
        guard status == .noValue || status == .attributeUnsupported || status == .success else {
            return nil
        }

        var children: CFTypeRef?
        guard AXUIElementCopyAttributeValue(app, kAXChildrenAttribute as CFString, &children) == .success,
              let elements = children as? [AXUIElement]
        else { return nil }

        return elements.first { element in
            var role: CFTypeRef?
            guard AXUIElementCopyAttributeValue(element, kAXRoleAttribute as CFString, &role) == .success,
                  (role as? String) == kAXWindowRole
            else { return false }
            return AXPrivate.windowID(of: element) == windowID
        }
    }

    /// There is no public constant for this one; `AXFullScreen` is the de-facto
    /// attribute every window manager reads. A full-screen window still reports
    /// a close button, so checking for the button alone would happily do the
    /// wrong thing to a tile in the Spaces strip.
    private static func isFullScreen(_ window: AXUIElement) -> Bool {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(window, "AXFullScreen" as CFString, &value) == .success,
              let value, CFGetTypeID(value) == CFBooleanGetTypeID()
        else { return false }
        return CFBooleanGetValue(unsafeDowncast(value, to: CFBoolean.self))
    }
}
