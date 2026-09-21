import CoreGraphics
import Foundation

// The places this app touches the outside world. Everything below this line is
// injectable, which is what keeps Core free of AppKit and testable as plain
// data in and data out.

/// Where a power-up's on/off switch is remembered between launches.
protocol PowerUpPreferenceStoring: AnyObject, Sendable {
    func isEnabled(_ id: PowerUpID) -> Bool
    func setEnabled(_ enabled: Bool, for id: PowerUpID)
}

/// Whether this process may drive other applications.
@MainActor
protocol PermissionSource {
    var isAccessibilityTrusted: Bool { get }
}

/// The window server's view of the screen.
///
/// Deliberately hands back the raw `CGWindowList` dictionaries rather than a
/// parsed type: the parsing is the part worth testing, and a test that builds
/// literal dictionaries with the real `kCGWindow*` keys is more faithful than
/// one that mocks a nicer shape than the system actually returns.
@MainActor
protocol WindowEnumerating {
    func onScreenWindows() -> [[String: Any]]
    func pid(forBundleIdentifier identifier: String) -> pid_t?
    func displayBounds() -> [CGRect]
}
