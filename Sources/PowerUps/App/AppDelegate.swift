import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {

    private var environment: AppEnvironment?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // The unit-test bundle is hosted by this very app, so `make test`
        // launches it for real. Building the environment there would put a
        // second PowerUps in the menu bar and start a permission poll — and, if
        // the power-up happened to be enabled, a live event tap — underneath
        // whatever the machine is actually doing.
        guard ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else { return }

        let environment = AppEnvironment()
        self.environment = environment
        environment.start()
    }

    func applicationWillTerminate(_ notification: Notification) {
        // Event taps are torn down explicitly rather than left to process exit:
        // a session tap that outlives its owner by even a moment is a middle
        // click the user loses.
        environment?.stop()
    }

    /// Launching an app that is already running is the user looking for it.
    /// There is no Dock icon to bounce, so the Settings window is the answer.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        NSApp.activate()
        return true
    }
}
