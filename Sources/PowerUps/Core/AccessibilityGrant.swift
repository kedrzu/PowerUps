import Foundation

/// Whether the Accessibility grant the system reports actually works.
///
/// `AXIsProcessTrusted()` answers from TCC's table. The table can say yes while
/// the grant is dead: TCC stored the app's code requirement when the user
/// granted, and when the running binary no longer satisfies it — the signing
/// certificate was revoked, or the stored requirement pinned a certificate that
/// has since been replaced — the window server refuses the event tap anyway.
/// System Settings still shows the switch on, and the menu used to say nothing.
///
/// The only signal is the refusal itself: `CGEvent.tapCreate` returning nil
/// while the process is trusted. This records it and turns it into an
/// availability the menu can show.
struct AccessibilityGrant: Equatable, Sendable {

    private(set) var isRefused = false

    /// The event tap could not be created. Counts only while trusted: without
    /// the grant a refusal is expected and says nothing new.
    mutating func tapRefused(isTrusted: Bool) {
        if isTrusted { isRefused = true }
    }

    /// The event tap was created, so whatever was wrong is not any more.
    mutating func tapInstalled() {
        isRefused = false
    }

    /// The availability for a reading of `AXIsProcessTrusted()`.
    ///
    /// Seeing the grant withdrawn clears a refusal: the user removing PowerUps
    /// from the list and adding it again — the fix the menu suggests — makes a
    /// new grant, and a new grant deserves a new attempt.
    mutating func availability(isTrusted: Bool) -> PowerUpAvailability {
        guard isTrusted else {
            isRefused = false
            return .missingPermission(.accessibility)
        }
        return isRefused ? .permissionNotEffective(.accessibility) : .available
    }
}

/// The Accessibility line of the Settings window, one fact for the whole app.
enum AccessibilityStatus: Equatable, Sendable {
    case granted
    case missing
    /// Reported as granted, refused in practice. See `AccessibilityGrant`.
    case notEffective

    static func from(isTrusted: Bool, availabilities: [PowerUpAvailability]) -> AccessibilityStatus {
        guard isTrusted else { return .missing }
        let refused = availabilities.contains(.permissionNotEffective(.accessibility))
        return refused ? .notEffective : .granted
    }
}
