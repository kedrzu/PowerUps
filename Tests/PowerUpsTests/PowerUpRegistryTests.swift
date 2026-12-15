import XCTest

@testable import PowerUps

@MainActor
final class PowerUpRegistryTests: XCTestCase {

    private let id = PowerUpID(rawValue: "test.spy")

    private func makeRegistry() -> (PowerUpRegistry, SpyPowerUp) {
        let registry = PowerUpRegistry(store: FakePowerUpStore())
        let spy = SpyPowerUp(id: id)
        registry.register(spy)
        return (registry, spy)
    }

    func testDefaultsToOff() {
        let (registry, spy) = makeRegistry()
        registry.reconcile()
        XCTAssertEqual(spy.activateCount, 0)
        XCTAssertFalse(registry.isEnabled(id))
    }

    func testEnablingAnAvailablePowerUpActivatesItOnce() {
        let (registry, spy) = makeRegistry()
        registry.setEnabled(true, for: id)
        XCTAssertEqual(spy.activateCount, 1)
        registry.reconcile()
        registry.reconcile()
        XCTAssertEqual(spy.activateCount, 1, "reconcile jest idempotentne")
    }

    func testEnablingWithoutPermissionDoesNotActivate() {
        let (registry, spy) = makeRegistry()
        spy.availability = .missingPermission(.accessibility)
        registry.setEnabled(true, for: id)
        XCTAssertEqual(spy.activateCount, 0)
        XCTAssertTrue(registry.isEnabled(id), "życzenie użytkownika jest zapamiętane mimo braku zgody")
    }

    /// The point of the whole design: the grant arriving later is enough, with
    /// no second trip to the switch.
    func testPermissionArrivingLaterStartsIt() {
        let (registry, spy) = makeRegistry()
        spy.availability = .missingPermission(.accessibility)
        registry.setEnabled(true, for: id)

        spy.availability = .available
        registry.reconcile()
        XCTAssertEqual(spy.activateCount, 1)
    }

    func testPermissionRevokedStopsIt() {
        let (registry, spy) = makeRegistry()
        registry.setEnabled(true, for: id)

        spy.availability = .missingPermission(.accessibility)
        registry.reconcile()
        XCTAssertEqual(spy.deactivateCount, 1)
        XCTAssertFalse(registry.isRunning(id))
    }

    func testDisablingStopsItOnce() {
        let (registry, spy) = makeRegistry()
        registry.setEnabled(true, for: id)
        registry.setEnabled(false, for: id)
        XCTAssertEqual(spy.deactivateCount, 1)
        registry.reconcile()
        XCTAssertEqual(spy.deactivateCount, 1)
    }

    func testRegisteringTwiceKeepsOneEntry() {
        let registry = PowerUpRegistry(store: FakePowerUpStore())
        registry.register(SpyPowerUp(id: id))
        registry.register(SpyPowerUp(id: id))
        XCTAssertEqual(registry.order, [id])
    }
}
