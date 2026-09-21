import AppKit
import SwiftUI

/// The only window PowerUps has.
@MainActor
final class SettingsWindowController: NSWindowController, NSWindowDelegate {

    init(model: PowerUpsViewModel) {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: SettingsMetrics.windowWidth, height: 320),
                              styleMask: [.titled, .closable],
                              backing: .buffered,
                              defer: false)
        window.title = "PowerUps"
        window.isReleasedWhenClosed = false
        super.init(window: window)
        window.delegate = self

        let hosting = NSHostingView(rootView: SettingsView(model: model))
        window.contentView = hosting
        // From the view's own measurement: the column is a fixed width and a
        // content-driven height, so it knows better than a guessed constant.
        window.setContentSize(hosting.fittingSize)
        window.center()
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    func present() {
        // An accessory app cannot bring a window forward by ordering it front
        // alone — nothing would give it focus, and it would open behind whatever
        // the user is looking at.
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
    }
}
