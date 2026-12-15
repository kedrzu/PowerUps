import CoreGraphics
import XCTest

@testable import PowerUps

final class ThumbnailInfoTests: XCTestCase {

    func testKeepsOrdinaryWindows() throws {
        let entries = [
            windowEntry(
                number: 61483, pid: 33646, layer: 0, owner: "Arc",
                bounds: CGRect(x: 782, y: 930, width: 634, height: 497))
        ]
        let result = [ThumbnailInfo].actionable(from: entries, excludingPIDs: [])
        // `XCTUnwrap` rather than `result[0]`: an empty result is exactly the
        // failure this test exists to catch, and subscripting it would trap and
        // take every later test down with it.
        let window = try XCTUnwrap(result.first)
        XCTAssertEqual(result.count, 1)
        XCTAssertEqual(window.windowID, 61483)
        XCTAssertEqual(window.ownerPID, 33646)
        XCTAssertEqual(window.frame, CGRect(x: 782, y: 930, width: 634, height: 497))
    }

    /// Layer 17 is the app-icon badge the Dock paints under each tile, layer 25
    /// is Control Centre. Neither is a window anyone means to close.
    func testDropsEverythingOffLayerZero() {
        let entries = [windowEntry(layer: 17), windowEntry(layer: 25), windowEntry(layer: 18)]
        XCTAssertTrue([ThumbnailInfo].actionable(from: entries, excludingPIDs: []).isEmpty)
    }

    func testDropsExcludedPIDs() {
        let entries = [windowEntry(number: 1, pid: 100), windowEntry(number: 2, pid: 200)]
        let result = [ThumbnailInfo].actionable(from: entries, excludingPIDs: [100])
        XCTAssertEqual(result.map(\.windowID), [2])
    }

    func testDropsDegenerateFrames() {
        let entries = [
            windowEntry(bounds: CGRect(x: 0, y: 0, width: 0, height: 0)),
            windowEntry(bounds: CGRect(x: 0, y: 0, width: 800, height: 1)),
        ]
        XCTAssertTrue([ThumbnailInfo].actionable(from: entries, excludingPIDs: []).isEmpty)
    }

    /// Read while an animation is rewriting it. Must yield nothing, not a trap.
    func testMalformedEntryIsSkippedNotFatal() {
        let entries = [windowEntry(number: nil), windowEntry(bounds: nil), windowEntry(number: 7)]
        let result = [ThumbnailInfo].actionable(from: entries, excludingPIDs: [])
        XCTAssertEqual(result.map(\.windowID), [7])
    }

    func testPreservesFrontToBackOrder() {
        let entries = [windowEntry(number: 1), windowEntry(number: 2), windowEntry(number: 3)]
        let result = [ThumbnailInfo].actionable(from: entries, excludingPIDs: [])
        XCTAssertEqual(result.map(\.windowID), [1, 2, 3])
    }

    /// Mid-retile the window server briefly reports tiles parked off-screen.
    func testDropsFramesNotOnAnyDisplay() {
        let screen = CGRect(x: 0, y: 0, width: 3360, height: 1890)
        let entries = [
            windowEntry(number: 1, bounds: CGRect(x: 100, y: 100, width: 200, height: 150)),
            windowEntry(number: 2, bounds: CGRect(x: -4000, y: 100, width: 200, height: 150)),
        ]
        let result = [ThumbnailInfo].actionable(from: entries, excludingPIDs: [], displays: [screen])
        XCTAssertEqual(result.map(\.windowID), [1])
    }

    /// A second display left of the primary lives at negative x, and must not be
    /// mistaken for the off-screen case above.
    func testKeepsFramesOnASecondaryDisplayAtNegativeCoordinates() {
        let primary = CGRect(x: 0, y: 0, width: 1920, height: 1080)
        let left = CGRect(x: -1920, y: 0, width: 1920, height: 1080)
        let entries = [windowEntry(number: 9, bounds: CGRect(x: -1500, y: 200, width: 400, height: 300))]
        let result = [ThumbnailInfo].actionable(from: entries, excludingPIDs: [], displays: [primary, left])
        XCTAssertEqual(result.map(\.windowID), [9])
    }
}

final class ThumbnailHitTestTests: XCTestCase {

    private func thumbnail(_ id: CGWindowID, _ frame: CGRect) -> ThumbnailInfo {
        ThumbnailInfo(windowID: id, ownerPID: 1, ownerName: "App", frame: frame)
    }

    func testFrontmostWins() {
        let list = [
            thumbnail(1, CGRect(x: 0, y: 0, width: 100, height: 100)),
            thumbnail(2, CGRect(x: 50, y: 50, width: 100, height: 100)),
        ]
        XCTAssertEqual(list.frontmost(containing: CGPoint(x: 60, y: 60))?.windowID, 1)
    }

    func testMissReturnsNil() {
        let list = [thumbnail(1, CGRect(x: 0, y: 0, width: 100, height: 100))]
        XCTAssertNil(list.frontmost(containing: CGPoint(x: 500, y: 500)))
    }

    /// `CGRect.contains` is half-open: the min edge is inside, the max edge is not.
    func testEdgeBehaviour() {
        let list = [thumbnail(1, CGRect(x: 10, y: 10, width: 100, height: 100))]
        XCTAssertEqual(list.frontmost(containing: CGPoint(x: 10, y: 10))?.windowID, 1)
        XCTAssertNil(list.frontmost(containing: CGPoint(x: 110, y: 110)))
    }

    func testNegativeCoordinatesHit() {
        let list = [thumbnail(1, CGRect(x: -1920, y: -200, width: 400, height: 300))]
        XCTAssertEqual(list.frontmost(containing: CGPoint(x: -1800, y: -100))?.windowID, 1)
    }

    func testEmptyListIsAMiss() {
        XCTAssertNil([ThumbnailInfo]().frontmost(containing: .zero))
    }
}
