import CoreGraphics
import Foundation

/// One read of a window's full-screen state.
struct FullScreenReading: Equatable, Sendable {
    let windowID: CGWindowID
    let isFullScreen: Bool
}

/// What happens after one Escape that reached a window known to be in full
/// screen: does it leave, and is it back yet.
///
/// The rule it encodes is the safety argument of the power-up: **a window is put
/// back only if it was in full screen before the Escape and is seen windowed
/// within moments after it.** A window that stays in full screen (the Escape
/// closed a sheet or a find bar) or stops answering ends the watch without
/// anything being touched. The Escape itself is never intercepted; it has been
/// delivered by the time this runs.
///
/// "Before the Escape" has to come from the caller's cache, not from a read
/// here: measured on macOS 26.7.3, a read sent the moment the key monitor fires
/// is answered only after the app has handled the key, and already says
/// windowed.
///
/// Times are seconds since the Escape, so the reducer has no clock of its own.
struct EscapeExitWatch {

    /// Measured on macOS 26.7.3: `AXFullScreen` reads `false` 82–119 ms after
    /// the Escape (TextEdit, Preview). Five times that is generous; past it the
    /// Escape was handled by something in the app and the window stays put.
    static let exitDeadline: TimeInterval = 0.6
    static let pollInterval: TimeInterval = 0.04

    /// AppKit refuses to re-enter full screen while the exit animation runs: a
    /// request flips `AXFullScreen` to `true` for ~10 ms and back. Measured: the
    /// attempt ~700 ms after the Escape takes, earlier ones bounce. So retry on
    /// a beat, and give up when it is clear the app will not take it.
    static let restoreRetryInterval: TimeInterval = 0.25
    static let restoreDeadline: TimeInterval = 3.0

    /// A bounced request reads `true` for one brief moment, so a single `true`
    /// is not proof. Two readings this far apart are.
    static let confirmInterval: TimeInterval = 0.15

    enum Step: Equatable {
        /// Read the window again after this many seconds.
        case poll(after: TimeInterval)
        /// Ask for full screen now, then read again after `restoreRetryInterval`.
        case restore(CGWindowID)
        case finish(Outcome)
    }

    enum Outcome: String, Sendable {
        /// The Escape was handled inside the app; full screen never ended.
        case stayedFullScreen
        /// The window or the app stopped answering.
        case windowGone
        case restored
        case gaveUp
    }

    private enum Phase {
        case watching
        case restoring(exitedAt: TimeInterval, seenBack: Bool)
    }

    let windowID: CGWindowID
    private var phase = Phase.watching

    /// - Parameter windowID: a window that was in full screen when the Escape
    ///   was pressed.
    init(windowID: CGWindowID) {
        self.windowID = windowID
    }

    mutating func observe(_ reading: FullScreenReading?, at now: TimeInterval) -> Step {
        // Readings of another window say nothing about this one.
        let reading = reading?.windowID == windowID ? reading : nil
        switch phase {
        case .watching:
            return watch(reading, at: now)
        case .restoring(let exitedAt, let seenBack):
            return restore(reading, at: now, exitedAt: exitedAt, seenBack: seenBack)
        }
    }

    private mutating func watch(_ reading: FullScreenReading?, at now: TimeInterval) -> Step {
        guard let reading else {
            // Unanswered once is not gone: an app mid-transition can miss a read.
            return now >= Self.exitDeadline ? .finish(.windowGone) : .poll(after: Self.pollInterval)
        }
        if reading.isFullScreen {
            return now >= Self.exitDeadline ? .finish(.stayedFullScreen) : .poll(after: Self.pollInterval)
        }
        phase = .restoring(exitedAt: now, seenBack: false)
        return .restore(windowID)
    }

    private mutating func restore(
        _ reading: FullScreenReading?,
        at now: TimeInterval,
        exitedAt: TimeInterval,
        seenBack: Bool
    ) -> Step {
        if reading?.isFullScreen == true {
            if seenBack { return .finish(.restored) }
            phase = .restoring(exitedAt: exitedAt, seenBack: true)
            return .poll(after: Self.confirmInterval)
        }
        phase = .restoring(exitedAt: exitedAt, seenBack: false)
        return now - exitedAt >= Self.restoreDeadline ? .finish(.gaveUp) : .restore(windowID)
    }
}
