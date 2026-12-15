import CoreGraphics
import Foundation

/// Which key presses can have sent a window out of full screen.
///
/// Only the bare key counts. The exit the user complains about is the bare
/// Escape; a chord (⌥⎋, ⇧⎋, ⌘⎋) is something an app or the user bound on
/// purpose, and a full-screen exit that follows one is not second-guessed.
/// A held key's auto-repeats are the same press, not new ones.
enum EscapeKey {

    /// `kVK_Escape`.
    static let keyCode: UInt16 = 53

    private static let chordModifiers: CGEventFlags = [.maskCommand, .maskControl, .maskAlternate, .maskShift]

    static func isPlainPress(keyCode: UInt16, modifiers: CGEventFlags, isRepeat: Bool) -> Bool {
        keyCode == Self.keyCode && !isRepeat && modifiers.intersection(chordModifiers).isEmpty
    }
}
