import CoreGraphics
import XCTest

@testable import PowerUps

final class ScreenGeometryTests: XCTestCase {

    private let pivot: CGFloat = 1890

    func testFlipsTopLeftToBottomLeft() {
        let cg = CGRect(x: 100, y: 0, width: 400, height: 300)
        let appKit = ScreenGeometry.appKitFrame(fromCG: cg, pivotHeight: pivot)
        // A rect flush against the top of the screen sits `pivot - height` up
        // from the bottom.
        XCTAssertEqual(appKit, CGRect(x: 100, y: 1590, width: 400, height: 300))
    }

    func testRoundTrips() {
        let cg = CGRect(x: 782, y: 930, width: 634, height: 497)
        let appKit = ScreenGeometry.appKitFrame(fromCG: cg, pivotHeight: pivot)
        XCTAssertEqual(ScreenGeometry.cgFrame(fromAppKit: appKit, pivotHeight: pivot), cg)
    }

    /// A display above the primary lives at negative CG y, which becomes an
    /// AppKit y above the pivot rather than a negative one.
    func testDisplayAbovePrimary() {
        let cg = CGRect(x: 0, y: -1080, width: 1920, height: 1080)
        let appKit = ScreenGeometry.appKitFrame(fromCG: cg, pivotHeight: pivot)
        XCTAssertEqual(appKit, CGRect(x: 0, y: 1890, width: 1920, height: 1080))
        XCTAssertEqual(ScreenGeometry.cgFrame(fromAppKit: appKit, pivotHeight: pivot), cg)
    }

    func testDisplayLeftOfPrimaryKeepsItsNegativeX() {
        let cg = CGRect(x: -1920, y: 200, width: 400, height: 300)
        let appKit = ScreenGeometry.appKitFrame(fromCG: cg, pivotHeight: pivot)
        XCTAssertEqual(appKit.minX, -1920)
        XCTAssertEqual(ScreenGeometry.cgFrame(fromAppKit: appKit, pivotHeight: pivot), cg)
    }
}
