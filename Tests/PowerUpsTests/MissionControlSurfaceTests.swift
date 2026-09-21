import XCTest
@testable import PowerUps

final class MissionControlSurfaceTests: XCTestCase {

    private let dock: pid_t = 31653
    private let windowManager: pid_t = 978

    func testDockBackdropIsRecognised() {
        // The reading taken on macOS 26.6.2 with Mission Control open.
        let windows = [windowEntry(pid: Int(dock), layer: 18)]
        XCTAssertTrue(MissionControlSurface.isPresent(in: windows,
                                                      dockPID: dock,
                                                      windowManagerPID: windowManager))
    }

    func testWindowManagerBackdropIsRecognised() {
        let windows = [windowEntry(pid: Int(windowManager), layer: 19)]
        XCTAssertTrue(MissionControlSurface.isPresent(in: windows,
                                                      dockPID: dock,
                                                      windowManagerPID: windowManager))
    }

    /// Layer 20 is the Dock's own chrome and is present whenever Mission Control
    /// is, so an "any unusual Dock layer" rule would be right by accident here
    /// and wrong everywhere else.
    func testOrdinaryDockLayerIsNotTheBackdrop() {
        let windows = [windowEntry(pid: Int(dock), layer: 20),
                       windowEntry(pid: Int(dock), layer: 17)]
        XCTAssertFalse(MissionControlSurface.isPresent(in: windows,
                                                       dockPID: dock,
                                                       windowManagerPID: windowManager))
    }

    /// The layer alone is not the signal — some other process may use it.
    func testBackdropLayerOwnedBySomeoneElseIsIgnored() {
        let windows = [windowEntry(pid: 4242, layer: 18)]
        XCTAssertFalse(MissionControlSurface.isPresent(in: windows,
                                                       dockPID: dock,
                                                       windowManagerPID: windowManager))
    }

    func testWithoutPIDsNothingMatches() {
        let windows = [windowEntry(pid: Int(dock), layer: 18)]
        XCTAssertFalse(MissionControlSurface.isPresent(in: windows,
                                                       dockPID: nil,
                                                       windowManagerPID: nil))
    }

    /// On this machine the Dock's neighbours report as "Tapeta" and "Centrum
    /// sterowania". Nothing here may depend on a name.
    func testLocalisedOwnerNameIsIrrelevant() {
        let windows = [windowEntry(pid: Int(dock), layer: 18, owner: "Dok")]
        XCTAssertTrue(MissionControlSurface.isPresent(in: windows,
                                                      dockPID: dock,
                                                      windowManagerPID: nil))
    }

    func testMalformedEntriesAreSkipped() {
        let windows = [windowEntry(pid: nil, layer: 18),
                       windowEntry(pid: Int(dock), layer: nil)]
        XCTAssertFalse(MissionControlSurface.isPresent(in: windows,
                                                       dockPID: dock,
                                                       windowManagerPID: windowManager))
    }
}
