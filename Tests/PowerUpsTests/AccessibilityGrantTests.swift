import XCTest

@testable import PowerUps

final class AccessibilityGrantTests: XCTestCase {

    func testTrustedWithoutRefusalIsAvailable() {
        var grant = AccessibilityGrant()
        XCTAssertEqual(grant.availability(isTrusted: true), .available)
    }

    func testUntrustedIsMissing() {
        var grant = AccessibilityGrant()
        XCTAssertEqual(grant.availability(isTrusted: false), .missingPermission(.accessibility))
    }

    /// The revoked-certificate case: TCC says yes, the window server says no.
    func testRefusalWhileTrustedIsNotEffective() {
        var grant = AccessibilityGrant()
        grant.tapRefused(isTrusted: true)
        XCTAssertEqual(grant.availability(isTrusted: true), .permissionNotEffective(.accessibility))
    }

    func testRefusalWhileUntrustedIsOnlyMissing() {
        var grant = AccessibilityGrant()
        grant.tapRefused(isTrusted: false)
        XCTAssertFalse(grant.isRefused)
        XCTAssertEqual(grant.availability(isTrusted: true), .available)
    }

    /// Removing PowerUps from the list and adding it again is a new grant.
    func testWithdrawnGrantClearsTheRefusal() {
        var grant = AccessibilityGrant()
        grant.tapRefused(isTrusted: true)
        XCTAssertEqual(grant.availability(isTrusted: false), .missingPermission(.accessibility))
        XCTAssertEqual(grant.availability(isTrusted: true), .available)
    }

    func testInstalledTapClearsTheRefusal() {
        var grant = AccessibilityGrant()
        grant.tapRefused(isTrusted: true)
        grant.tapInstalled()
        XCTAssertEqual(grant.availability(isTrusted: true), .available)
    }

    func testStatusFollowsTrustThenRefusals() {
        XCTAssertEqual(AccessibilityStatus.from(isTrusted: false, availabilities: []), .missing)
        XCTAssertEqual(AccessibilityStatus.from(isTrusted: true, availabilities: [.available]), .granted)
        XCTAssertEqual(
            AccessibilityStatus.from(
                isTrusted: true,
                availabilities: [.available, .permissionNotEffective(.accessibility)]),
            .notEffective)
    }

    /// The registry runs only what is available, so a grant that is listed but
    /// not honoured stops the power-up the same way a missing one does.
    @MainActor
    func testRegistryStopsAPowerUpWhoseGrantIsNotEffective() {
        let registry = PowerUpRegistry(store: FakePowerUpStore())
        let spy = SpyPowerUp(id: PowerUpID(rawValue: "test.spy"))
        registry.register(spy)
        registry.setEnabled(true, for: spy.id)

        spy.availability = .permissionNotEffective(.accessibility)
        registry.reconcile()
        XCTAssertFalse(registry.isRunning(spy.id))
        XCTAssertTrue(registry.isEnabled(spy.id), "życzenie użytkownika zostaje")
    }
}
