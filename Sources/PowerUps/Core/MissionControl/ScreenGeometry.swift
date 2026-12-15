import CoreGraphics
import Foundation

/// The two screen coordinate systems macOS uses, and the one rule that keeps
/// them apart.
///
/// `kCGWindowBounds` and `CGEvent.location` are both **CG global**: origin at
/// the top-left of the menu-bar display, +Y downwards, spanning every display
/// with negative coordinates for anything above or left of it. Because they are
/// the same space, the hit test in `MissionControlSession` does no conversion at
/// all — it is a plain `CGRect.contains`.
///
/// `NSEvent.mouseLocation` and `NSWindow.frame` are **AppKit global**: bottom-left
/// origin, +Y upwards. Mixing the two is the single most common bug in this class
/// of app, which is why the conversion lives here, alone, instead of being
/// written inline wherever someone needs it — and why nothing on the click path
/// calls it.
enum ScreenGeometry {

    /// CG global → AppKit global.
    ///
    /// `pivotHeight` is the height of the **menu-bar** display, whichever display
    /// the rect itself is on: both systems pivot about that one screen.
    static func appKitFrame(fromCG rect: CGRect, pivotHeight: CGFloat) -> CGRect {
        CGRect(
            x: rect.minX,
            y: pivotHeight - rect.maxY,
            width: rect.width,
            height: rect.height)
    }

    /// AppKit global → CG global. The same reflection, so it is its own inverse.
    static func cgFrame(fromAppKit rect: CGRect, pivotHeight: CGFloat) -> CGRect {
        CGRect(
            x: rect.minX,
            y: pivotHeight - rect.maxY,
            width: rect.width,
            height: rect.height)
    }
}
