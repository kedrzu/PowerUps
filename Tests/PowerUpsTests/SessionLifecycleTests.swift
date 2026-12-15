import XCTest

@testable import PowerUps

final class SessionLifecycleTests: XCTestCase {

    func testOpensOnFirstSighting() {
        var lifecycle = SessionLifecycle()
        XCTAssertEqual(lifecycle.tick(surfacePresent: true), .begin)
        XCTAssertTrue(lifecycle.isActive)
    }

    func testDoesNotReopenWhileActive() {
        var lifecycle = SessionLifecycle()
        _ = lifecycle.tick(surfacePresent: true)
        XCTAssertEqual(lifecycle.tick(surfacePresent: true), .none)
        XCTAssertEqual(lifecycle.tick(surfacePresent: true), .none)
    }

    func testStaysSilentUntilTheFifthMiss() {
        var lifecycle = SessionLifecycle()
        _ = lifecycle.tick(surfacePresent: true)
        for _ in 0..<4 {
            XCTAssertEqual(lifecycle.tick(surfacePresent: false), .none)
            XCTAssertTrue(lifecycle.isActive)
        }
        XCTAssertEqual(lifecycle.tick(surfacePresent: false), .end)
        XCTAssertFalse(lifecycle.isActive)
    }

    /// The whole reason the debounce is lopsided: a three-finger swipe drops the
    /// backdrop for a few ticks and brings it straight back.
    func testReappearanceMidSwipeResetsTheCount() {
        var lifecycle = SessionLifecycle()
        _ = lifecycle.tick(surfacePresent: true)
        _ = lifecycle.tick(surfacePresent: false)
        _ = lifecycle.tick(surfacePresent: false)
        _ = lifecycle.tick(surfacePresent: false)

        XCTAssertEqual(lifecycle.tick(surfacePresent: true), .none, "sesja trwa, więc nie ma czego zaczynać")

        for _ in 0..<4 {
            XCTAssertEqual(lifecycle.tick(surfacePresent: false), .none)
        }
        XCTAssertEqual(lifecycle.tick(surfacePresent: false), .end)
    }

    func testMissesWhileClosedAreIgnored() {
        var lifecycle = SessionLifecycle()
        for _ in 0..<20 {
            XCTAssertEqual(lifecycle.tick(surfacePresent: false), .none)
        }
    }

    func testReopensAfterEnding() {
        var lifecycle = SessionLifecycle()
        _ = lifecycle.tick(surfacePresent: true)
        for _ in 0..<5 { _ = lifecycle.tick(surfacePresent: false) }
        XCTAssertEqual(lifecycle.tick(surfacePresent: true), .begin)
    }
}
