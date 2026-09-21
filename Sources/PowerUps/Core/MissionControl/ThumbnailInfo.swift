import CoreGraphics
import Foundation

/// One window as Mission Control is currently drawing it.
///
/// The name is a small lie that is worth telling: there is no separate thumbnail
/// object anywhere. While Mission Control is open the window server reports each
/// *real* window's `kCGWindowBounds` already scaled and moved to its tile in the
/// grid. Measured on this machine with Mission Control open, an Arc window came
/// back as `782,930 634x497` and a Finder window as `36,329 298x160` — grid
/// cells, not window frames.
///
/// That single fact is why this feature has no title matching, no aspect-ratio
/// tie-breaking and no duplicate-title disambiguation: `kCGWindowNumber` **is**
/// the real `CGWindowID` and `kCGWindowOwnerPID` **is** its process. There is
/// nothing to guess. (It is also the only way this could work here at all —
/// with the same probe, `kCGWindowName` was empty for every window, because
/// window titles need Screen Recording permission, which PowerUps does not ask
/// for and does not want.)
struct ThumbnailInfo: Equatable, Sendable {
    let windowID: CGWindowID
    let ownerPID: pid_t
    let ownerName: String
    let frame: CGRect
}

extension ThumbnailInfo {
    /// Fails rather than traps on a malformed entry: this is system data being
    /// read while it is actively being rewritten by an animation.
    init?(entry: [String: Any]) {
        guard let windowID = entry.windowID(kCGWindowNumber),
              let ownerPID = entry.pid(kCGWindowOwnerPID),
              let frame = entry.rect(kCGWindowBounds)
        else { return nil }

        self.init(windowID: windowID,
                  ownerPID: ownerPID,
                  ownerName: entry.string(kCGWindowOwnerName) ?? "",
                  frame: frame)
    }
}

extension Array where Element == ThumbnailInfo {

    /// The windows a middle click is allowed to act on.
    ///
    /// - `kCGWindowLayer == 0` keeps ordinary application windows and drops the
    ///   menu bar, the Control Centre items, the exposé backdrop and the little
    ///   app-icon badges the Dock paints under each tile (layer 17, 100x109).
    /// - `excludingPIDs` is matched by pid for the same reason the backdrop is:
    ///   owner names are localised.
    /// - Degenerate frames appear mid-animation and would swallow clicks.
    /// - An anchor outside every display is the window server reporting a tile
    ///   that is still flying to its place. Skipped when `displays` is empty, so
    ///   tests need not invent a screen.
    static func actionable(from entries: [[String: Any]],
                           excludingPIDs: Set<pid_t>,
                           displays: [CGRect] = []) -> [ThumbnailInfo] {
        entries.compactMap { entry -> ThumbnailInfo? in
            guard entry.int(kCGWindowLayer) == 0,
                  let info = ThumbnailInfo(entry: entry),
                  !excludingPIDs.contains(info.ownerPID),
                  info.frame.width > 1, info.frame.height > 1
            else { return nil }

            if !displays.isEmpty {
                let anchor = CGPoint(x: info.frame.midX, y: info.frame.midY)
                guard displays.contains(where: { $0.contains(anchor) }) else { return nil }
            }
            return info
        }
    }

    /// `CGWindowListCopyWindowInfo` returns front-to-back, so the first frame
    /// containing the point is the one the user is looking at.
    func frontmost(containing point: CGPoint) -> ThumbnailInfo? {
        first { $0.frame.contains(point) }
    }
}
