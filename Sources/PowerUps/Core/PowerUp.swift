import Foundation

/// A single, separately switchable improvement to macOS.
///
/// The protocol exists before there is a second power-up on purpose: the whole
/// app is a list of these, and the seam is cheaper to draw now than to carve out
/// of one feature later.

struct PowerUpID: RawRepresentable, Hashable, Sendable {
    let rawValue: String
}

extension PowerUpID {
    static let missionControlMiddleClickClose = PowerUpID(rawValue: "missionControl.middleClickClose")
    static let fullScreenKeepOnEscape = PowerUpID(rawValue: "fullScreen.keepOnEscape")
}

/// Something the system must grant before a power-up can run at all.
enum PowerUpRequirement: Hashable, Sendable {
    case accessibility
}

enum PowerUpAvailability: Equatable, Sendable {
    case available
    case missingPermission(PowerUpRequirement)
    /// The system reports the permission as granted, but refuses what it
    /// should allow. See `AccessibilityGrant`.
    case permissionNotEffective(PowerUpRequirement)
    case unsupported(reason: String)
}

/// The identity half is `nonisolated` so menus and SwiftUI can read it without a
/// hop; everything with a lifecycle is main-actor bound.
@MainActor
protocol PowerUp: AnyObject {
    nonisolated var id: PowerUpID { get }
    nonisolated var title: String { get }
    nonisolated var summary: String { get }
    nonisolated var requirements: Set<PowerUpRequirement> { get }

    var availability: PowerUpAvailability { get }

    func activate()
    func deactivate()
}
