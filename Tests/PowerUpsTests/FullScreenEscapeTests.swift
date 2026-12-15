import CoreGraphics
import XCTest

@testable import PowerUps

final class EscapeKeyTests: XCTestCase {

    func testBareEscapeCounts() {
        XCTAssertTrue(EscapeKey.isPlainPress(keyCode: 53, modifiers: [], isRepeat: false))
    }

    /// Caps Lock and the numeric-pad bit ride along on ordinary presses.
    func testNonChordFlagsDoNotDisqualify() {
        XCTAssertTrue(EscapeKey.isPlainPress(keyCode: 53, modifiers: [.maskAlphaShift], isRepeat: false))
        XCTAssertTrue(EscapeKey.isPlainPress(keyCode: 53, modifiers: [.maskNonCoalesced], isRepeat: false))
    }

    func testChordsAreLeftAlone() {
        for modifier: CGEventFlags in [.maskCommand, .maskControl, .maskAlternate, .maskShift] {
            XCTAssertFalse(EscapeKey.isPlainPress(keyCode: 53, modifiers: modifier, isRepeat: false))
        }
    }

    func testAutoRepeatIsNotANewPress() {
        XCTAssertFalse(EscapeKey.isPlainPress(keyCode: 53, modifiers: [], isRepeat: true))
    }

    func testOtherKeysAreIgnored() {
        XCTAssertFalse(EscapeKey.isPlainPress(keyCode: 3, modifiers: [], isRepeat: false))
    }
}

final class WebEngineSignatureTests: XCTestCase {

    /// The shapes measured in /Applications on macOS 26.7.3.
    func testChromiumAndElectronAndGeckoMatch() {
        XCTAssertTrue(
            WebEngineSignature.matches([
                "Google Chrome Framework.framework",
                "Google Chrome Helper (Renderer).app",
            ]))
        XCTAssertTrue(WebEngineSignature.matches(["ArcCore.framework", "Browser Helper (Renderer).app"]))
        XCTAssertTrue(WebEngineSignature.matches(["Electron Framework.framework", "Slack Helper (Renderer).app"]))
        XCTAssertTrue(WebEngineSignature.matches(["plugin-container.app", "XUL", "firefox"]))
        XCTAssertTrue(
            WebEngineSignature.matches([
                "Frameworks/Vivaldi Framework.framework/Versions/8/Helpers/Vivaldi Helper (Renderer).app"
            ]))
    }

    func testNativeAppsDoNotMatch() {
        XCTAssertFalse(WebEngineSignature.matches([]))
        XCTAssertFalse(WebEngineSignature.matches(["Sparkle.framework", "Sentry.framework", "IINA"]))
        // A helper that is not the renderer says nothing about the engine.
        XCTAssertFalse(WebEngineSignature.matches(["Foo Helper.app", "Foo Helper (GPU).app.bak"]))
    }
}

final class EscapeExitWatchTests: XCTestCase {

    private func full(_ id: CGWindowID = 7) -> FullScreenReading { FullScreenReading(windowID: id, isFullScreen: true) }
    private func windowed(_ id: CGWindowID = 7) -> FullScreenReading {
        FullScreenReading(windowID: id, isFullScreen: false)
    }

    /// The measured TextEdit timeline: full screen for ~100 ms, then windowed.
    func testExitAfterEscapeIsRestored() {
        var watch = EscapeExitWatch(windowID: 7)
        XCTAssertEqual(watch.observe(full(), at: 0.01), .poll(after: EscapeExitWatch.pollInterval))
        XCTAssertEqual(watch.observe(full(), at: 0.05), .poll(after: EscapeExitWatch.pollInterval))
        XCTAssertEqual(watch.observe(windowed(), at: 0.11), .restore(7))
    }

    /// Measured: the first read after the key monitor fires is answered only
    /// after the app handled the Escape. Already windowed is still an exit.
    func testWindowedAtTheFirstReadIsAnExit() {
        var watch = EscapeExitWatch(windowID: 7)
        XCTAssertEqual(watch.observe(windowed(), at: 0.02), .restore(7))
    }

    /// An Escape that closed a find bar or a sheet: full screen never ends.
    func testFullScreenThatHoldsEndsAtTheDeadline() {
        var watch = EscapeExitWatch(windowID: 7)
        XCTAssertEqual(watch.observe(full(), at: 0.3), .poll(after: EscapeExitWatch.pollInterval))
        XCTAssertEqual(watch.observe(full(), at: EscapeExitWatch.exitDeadline), .finish(.stayedFullScreen))
    }

    func testMissedReadIsRetriedUntilTheDeadline() {
        var watch = EscapeExitWatch(windowID: 7)
        XCTAssertEqual(watch.observe(nil, at: 0.1), .poll(after: EscapeExitWatch.pollInterval))
        XCTAssertEqual(watch.observe(nil, at: EscapeExitWatch.exitDeadline), .finish(.windowGone))
    }

    /// Safari's element full screen is its own window; another window going
    /// windowed is not the watched one leaving full screen.
    func testAnotherWindowSaysNothing() {
        var watch = EscapeExitWatch(windowID: 7)
        XCTAssertEqual(watch.observe(windowed(8), at: 0.1), .poll(after: EscapeExitWatch.pollInterval))
        XCTAssertEqual(watch.observe(windowed(8), at: EscapeExitWatch.exitDeadline), .finish(.windowGone))
    }

    /// Measured: AppKit bounces a request made during the exit animation — the
    /// window reads `true` for a moment and falls back. One `true` is not enough.
    func testRestoreIsConfirmedByTwoReadings() {
        var watch = EscapeExitWatch(windowID: 7)
        _ = watch.observe(windowed(), at: 0.11)

        XCTAssertEqual(watch.observe(full(), at: 0.36), .poll(after: EscapeExitWatch.confirmInterval))
        XCTAssertEqual(watch.observe(windowed(), at: 0.51), .restore(7), "odbita prośba, ponów")
        XCTAssertEqual(watch.observe(windowed(), at: 0.76), .restore(7))
        XCTAssertEqual(watch.observe(full(), at: 1.01), .poll(after: EscapeExitWatch.confirmInterval))
        XCTAssertEqual(watch.observe(full(), at: 1.16), .finish(.restored))
    }

    func testRestoreGivesUpAfterItsDeadline() {
        var watch = EscapeExitWatch(windowID: 7)
        _ = watch.observe(windowed(), at: 0.1)
        XCTAssertEqual(watch.observe(nil, at: 2.0), .restore(7))
        XCTAssertEqual(watch.observe(windowed(), at: 0.1 + EscapeExitWatch.restoreDeadline), .finish(.gaveUp))
    }
}
