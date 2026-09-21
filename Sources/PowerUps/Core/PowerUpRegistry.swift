import Foundation

/// Holds every power-up and owns the single rule that decides which of them run.
///
/// `reconcile()` is the only place that starts or stops anything. Launch, a
/// toggle, a permission granted and a permission revoked all do the same thing:
/// change an input and call it. There is no state machine that can drift out of
/// step with the switches, because there is no state machine.
@MainActor
final class PowerUpRegistry {

    private let store: any PowerUpPreferenceStoring
    private var powerUps: [PowerUpID: any PowerUp] = [:]
    private var running: Set<PowerUpID> = []

    /// Registration order, which is the order the UI lists them in.
    private(set) var order: [PowerUpID] = []

    init(store: any PowerUpPreferenceStoring) {
        self.store = store
    }

    func register(_ powerUp: any PowerUp) {
        guard powerUps[powerUp.id] == nil else { return }
        powerUps[powerUp.id] = powerUp
        order.append(powerUp.id)
    }

    func powerUp(_ id: PowerUpID) -> (any PowerUp)? { powerUps[id] }

    func isEnabled(_ id: PowerUpID) -> Bool { store.isEnabled(id) }

    func isRunning(_ id: PowerUpID) -> Bool { running.contains(id) }

    func availability(_ id: PowerUpID) -> PowerUpAvailability {
        powerUps[id]?.availability ?? .unsupported(reason: "nie zarejestrowany")
    }

    func setEnabled(_ enabled: Bool, for id: PowerUpID) {
        store.setEnabled(enabled, for: id)
        reconcile()
    }

    /// Desired state is `enabled && available`. Idempotent — safe to call on
    /// launch, on every toggle, and on every permission poll.
    func reconcile() {
        for id in order {
            guard let powerUp = powerUps[id] else { continue }
            let desired = store.isEnabled(id) && powerUp.availability == .available
            switch (desired, running.contains(id)) {
            case (true, false):
                powerUp.activate()
                running.insert(id)
            case (false, true):
                powerUp.deactivate()
                running.remove(id)
            default:
                break
            }
        }
    }
}
