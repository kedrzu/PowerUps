import Foundation
import ServiceManagement

/// Where the switches live between launches.
///
/// `@unchecked Sendable` because `UserDefaults` is documented as thread-safe and
/// this type adds no state of its own — the only thing the compiler cannot see
/// is that guarantee.
final class UserDefaultsPowerUpStore: PowerUpPreferenceStoring, @unchecked Sendable {

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// Absent reads as `false`, and that is the default that matters: a power-up
    /// that needs a permission must never switch itself on after an install and
    /// provoke a prompt nobody asked for.
    func isEnabled(_ id: PowerUpID) -> Bool {
        defaults.bool(forKey: key(id))
    }

    func setEnabled(_ enabled: Bool, for id: PowerUpID) {
        defaults.set(enabled, forKey: key(id))
    }

    private func key(_ id: PowerUpID) -> String { "powerUp.\(id.rawValue).enabled" }
}

@MainActor
enum LoginItem {

    static var isEnabled: Bool { SMAppService.mainApp.status == .enabled }

    /// Returns whether the request took. The system can refuse — most often
    /// because the app is running from somewhere Launch Services will not
    /// register, like a build directory.
    @discardableResult
    static func setEnabled(_ enabled: Bool) -> Bool {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            return true
        } catch {
            return false
        }
    }
}
