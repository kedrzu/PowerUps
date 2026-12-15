import Foundation

/// Escape no longer takes a window out of native full screen.
///
/// Like the Mission Control power-up, this is only availability, on and off;
/// the mechanism, and why it reacts instead of intercepting, is in
/// `FullScreenEscapeSession`.
@MainActor
final class FullScreenEscapePowerUp: PowerUp {

    nonisolated let id = PowerUpID.fullScreenKeepOnEscape
    nonisolated let title = "Esc nie wychodzi z pełnego ekranu"
    nonisolated let summary = "Okno, które po naciśnięciu Esc opuściło pełny ekran, od razu na niego wraca."
    nonisolated let requirements: Set<PowerUpRequirement> = [.accessibility]

    private let session = FullScreenEscapeSession()

    var availability: PowerUpAvailability {
        guard AXPrivate.isAvailable else {
            // Without the bridge the window that left full screen cannot be told
            // apart from its neighbours, and guessing is how the wrong one moves.
            return .unsupported(reason: "ten system nie udostępnia mostka AX do okien")
        }
        guard AccessibilityPermission.isTrusted else {
            return .missingPermission(.accessibility)
        }
        return .available
    }

    func activate() { session.start() }
    func deactivate() { session.stop() }
}
