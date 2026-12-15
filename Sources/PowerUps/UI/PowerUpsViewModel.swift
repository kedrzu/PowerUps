import Foundation

/// One power-up, flattened for display.
///
/// A value rather than the live object so the menu and the Settings window read
/// the same snapshot and cannot disagree about what is on.
struct PowerUpRow: Identifiable, Equatable {
    let id: PowerUpID
    let title: String
    let summary: String
    let isEnabled: Bool
    let availability: PowerUpAvailability

    /// What the row has to say about itself beyond on/off.
    var note: String? {
        switch availability {
        case .available:
            return nil
        case .missingPermission(.accessibility):
            return "Wymaga uprawnienia Dostępność"
        case .permissionNotEffective(.accessibility):
            return "Uprawnienie Dostępność nie działa — usuń PowerUps z listy i dodaj ponownie"
        case .unsupported(let reason):
            return "Niedostępne: \(reason)"
        }
    }

    /// Enabled but not running, because the system has not let it.
    var isBlocked: Bool { isEnabled && availability != .available }
}

@MainActor
@Observable
final class PowerUpsViewModel {

    var rows: [PowerUpRow] = []
    var accessibility: AccessibilityStatus = .missing
    var launchAtLogin = false

    @ObservationIgnored var onToggle: ((PowerUpID, Bool) -> Void)?
    @ObservationIgnored var onGrantAccessibility: (() -> Void)?
    @ObservationIgnored var onLaunchAtLoginChanged: ((Bool) -> Void)?
}
