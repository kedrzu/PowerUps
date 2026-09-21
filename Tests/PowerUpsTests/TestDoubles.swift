import CoreGraphics
import Foundation
@testable import PowerUps

final class FakePowerUpStore: PowerUpPreferenceStoring, @unchecked Sendable {
    private var values: [PowerUpID: Bool] = [:]
    func isEnabled(_ id: PowerUpID) -> Bool { values[id] ?? false }
    func setEnabled(_ enabled: Bool, for id: PowerUpID) { values[id] = enabled }
}

@MainActor
final class SpyPowerUp: PowerUp {
    nonisolated let id: PowerUpID
    nonisolated let title = "Spy"
    nonisolated let summary = "Spy"
    nonisolated let requirements: Set<PowerUpRequirement> = []

    var availability: PowerUpAvailability = .available
    private(set) var activateCount = 0
    private(set) var deactivateCount = 0

    init(id: PowerUpID) { self.id = id }

    func activate() { activateCount += 1 }
    func deactivate() { deactivateCount += 1 }
}

/// Builds a `CGWindowList` entry with the real system keys, so the parsing under
/// test meets exactly the shape the system hands over.
func windowEntry(number: Int? = 1,
                 pid: Int? = 100,
                 layer: Int? = 0,
                 owner: String? = "App",
                 bounds: CGRect? = CGRect(x: 0, y: 0, width: 100, height: 80)) -> [String: Any] {
    var entry: [String: Any] = [:]
    if let number { entry[kCGWindowNumber as String] = number }
    if let pid { entry[kCGWindowOwnerPID as String] = pid }
    if let layer { entry[kCGWindowLayer as String] = layer }
    if let owner { entry[kCGWindowOwnerName as String] = owner }
    if let bounds { entry[kCGWindowBounds as String] = bounds.dictionaryRepresentation }
    return entry
}
