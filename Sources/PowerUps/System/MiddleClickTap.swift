import CoreGraphics
import Foundation

/// A session-level event tap that sees middle clicks before Mission Control does.
///
/// It is created and destroyed around a single Mission Control session, and that
/// is the whole guarantee that ordinary middle clicks — closing a browser tab,
/// opening a link in a new one — stay untouched: outside Mission Control there
/// is no tap installed at all.
@MainActor
final class MiddleClickTap {

    /// Each handler returns `true` to let the event through, `false` to swallow it.
    struct Handlers {
        var onMiddleDown: @MainActor (CGPoint) -> Bool
        var onMiddleUp: @MainActor (CGPoint) -> Bool
    }

    private var tap: CFMachPort?
    private var source: CFRunLoopSource?
    fileprivate var handlers: Handlers?

    var isRunning: Bool { tap != nil }

    /// Returns `false` when the tap could not be created, which in practice means
    /// the window server does not honour this process's Accessibility grant:
    /// there is none, or TCC lists one the current signature no longer satisfies.
    /// Treat it as a second, independent permission check — the one that cannot
    /// be fooled by a stale row in System Settings.
    @discardableResult
    func start(handlers: Handlers) -> Bool {
        guard tap == nil else { return true }
        self.handlers = handlers

        let mask = CGEventMask(
            (1 << CGEventType.otherMouseDown.rawValue)
                | (1 << CGEventType.otherMouseUp.rawValue))

        guard
            let created = CGEvent.tapCreate(
                // Session level, not HID: HID needs root and sees events before
                // remapping. This sits between the two, which is where we beat
                // Mission Control to the click.
                tap: .cgSessionEventTap,
                // Ahead of taps installed by BetterTouchTool, Karabiner and friends.
                place: .headInsertEventTap,
                // Must be an active tap. A listen-only tap cannot drop an event.
                options: .defaultTap,
                eventsOfInterest: mask,
                callback: middleClickTapCallback,
                // Unretained: the tap's lifetime sits strictly inside this object's.
                userInfo: Unmanaged.passUnretained(self).toOpaque()
            )
        else {
            self.handlers = nil
            return false
        }

        let runLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, created, 0)
        // INVARIANT: the main run loop, and nowhere else. `handle(type:event:)`
        // below calls `MainActor.assumeIsolated`, which is sound only because
        // this line guarantees the callback fires on the main thread.
        CFRunLoopAddSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
        CGEvent.tapEnable(tap: created, enable: true)

        tap = created
        source = runLoopSource
        return true
    }

    func stop() {
        if let tap {
            CGEvent.tapEnable(tap: tap, enable: false)
            if let source {
                CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
            }
            CFMachPortInvalidate(tap)
        }
        tap = nil
        source = nil
        handlers = nil
    }

    fileprivate func reenable() {
        guard let tap else { return }
        CGEvent.tapEnable(tap: tap, enable: true)
    }

    /// Called straight from the C callback, on the main thread.
    ///
    /// The event is read into plain scalars *before* the hop, so nothing
    /// non-`Sendable` ever leaves this frame — `CGEvent` is not `Sendable` and
    /// must not be captured by the closure below.
    ///
    /// `MainActor.assumeIsolated` rather than `Task { @MainActor in … }` because
    /// the verdict has to be returned synchronously: by the time a task ran, the
    /// event would already have been delivered.
    fileprivate nonisolated func handle(type: CGEventType, event: CGEvent) -> Bool {
        #if DEBUG
            dispatchPrecondition(condition: .onQueue(.main))
        #endif
        // Buttons 2…31 all arrive as `.otherMouseDown`. 0 is left, 1 is right.
        guard event.getIntegerValueField(.mouseEventButtonNumber) == 2 else { return true }
        let location = event.location

        return MainActor.assumeIsolated {
            switch type {
            case .otherMouseDown: return handlers?.onMiddleDown(location) ?? true
            case .otherMouseUp: return handlers?.onMiddleUp(location) ?? true
            default: return true
            }
        }
    }
}

/// Top-level, so it converts to a bare `@convention(c)` function pointer. The
/// only channel back to Swift state is `refcon`.
private func middleClickTapCallback(
    proxy: CGEventTapProxy,
    type: CGEventType,
    event: CGEvent,
    refcon: UnsafeMutableRawPointer?
) -> Unmanaged<CGEvent>? {
    guard let refcon else { return Unmanaged.passUnretained(event) }
    let tap = Unmanaged<MiddleClickTap>.fromOpaque(refcon).takeUnretainedValue()

    // These arrive as event *types*, not as errors, and must be handled before
    // anything else — the system disables a tap whose callback ran long, and a
    // tap that is never re-enabled fails silently for the rest of the session.
    if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
        MainActor.assumeIsolated { tap.reenable() }
        return Unmanaged.passUnretained(event)
    }

    return tap.handle(type: type, event: event) ? Unmanaged.passUnretained(event) : nil
}
