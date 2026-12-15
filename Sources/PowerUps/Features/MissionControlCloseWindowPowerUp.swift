import Foundation

/// Close a window from Mission Control with the middle mouse button.
///
/// The power-up itself is almost nothing — availability, on, off. Everything
/// that is actually hard lives in `MissionControlSession`, and that is the point
/// of the split: the registry never learns what an event tap is.
@MainActor
final class MissionControlCloseWindowPowerUp: PowerUp {

    nonisolated let id = PowerUpID.missionControlMiddleClickClose
    nonisolated let title = "Zamykanie okien w Mission Control"
    nonisolated let summary = "Środkowy przycisk myszy na miniaturze zamyka okno, bez wychodzenia z Mission Control."
    nonisolated let requirements: Set<PowerUpRequirement> = [.accessibility]

    private let session: MissionControlSession
    private var grant = AccessibilityGrant()

    /// Raised when the session discovers the grant is gone or not honoured, so
    /// the app can reconcile and the menu can say so.
    var onAvailabilityChanged: (() -> Void)?

    init(windows: any WindowEnumerating) {
        session = MissionControlSession(windows: windows)
        session.onTapRefused = { [weak self] in
            guard let self else { return }
            self.grant.tapRefused(isTrusted: AccessibilityPermission.isTrusted)
            self.onAvailabilityChanged?()
        }
        session.onTapInstalled = { [weak self] in self?.grant.tapInstalled() }
    }

    var availability: PowerUpAvailability {
        guard AXPrivate.isAvailable else {
            // The CGWindowID → AXUIElement bridge is the one thing here with no
            // public substitute. Without it there is nothing honest to offer.
            return .unsupported(reason: "ten system nie udostępnia mostka AX do okien")
        }
        // Read on every reconcile and every menu refresh, which is also how a
        // withdrawn grant clears a refusal recorded against the previous one.
        return grant.availability(isTrusted: AccessibilityPermission.isTrusted)
    }

    func activate() { session.start() }
    func deactivate() { session.stop() }
}
