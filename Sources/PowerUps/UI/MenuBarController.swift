import AppKit

/// The only permanent surface PowerUps has.
///
/// The app is an accessory with no Dock icon, so this is the door to everything
/// — and it carries the switches directly, because a list of four toggles does
/// not need a window to be reached.
///
/// `NSMenu` rather than SwiftUI's `MenuBarExtra`: a blocked power-up has to read
/// as a disabled row with a reason under it, and that is not a shape
/// `MenuBarExtra` will make.
///
/// `NSObject` only because `NSMenuDelegate` refines `NSObjectProtocol`.
@MainActor
final class MenuBarController: NSObject, NSMenuDelegate {

    private var item: NSStatusItem?
    private var rows: [PowerUpRow] = []

    var onToggle: ((PowerUpID, Bool) -> Void)?
    var onGrantAccessibility: (() -> Void)?
    var onRequestSettings: (() -> Void)?
    var onRequestQuit: (() -> Void)?
    /// Asked for a fresh reading just before the menu opens, so the states shown
    /// are the ones that hold now and not the ones from the last refresh.
    var onWillOpenMenu: (() -> Void)?

    func setVisible(_ visible: Bool) {
        if visible {
            guard item == nil else { return }
            let status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
            status.button?.image = NSImage(
                systemSymbolName: "bolt.fill",
                accessibilityDescription: "PowerUps")
            status.button?.toolTip = "PowerUps"
            let menu = NSMenu()
            menu.delegate = self
            status.menu = menu
            item = status
        } else {
            guard let item else { return }
            NSStatusBar.system.removeStatusItem(item)
            self.item = nil
        }
    }

    func apply(rows: [PowerUpRow]) {
        self.rows = rows
    }

    // MARK: NSMenuDelegate

    func menuNeedsUpdate(_ menu: NSMenu) {
        onWillOpenMenu?()
        menu.removeAllItems()

        for (index, row) in rows.enumerated() {
            let item = NSMenuItem(
                title: row.title,
                action: #selector(togglePowerUp(_:)),
                keyEquivalent: "")
            item.target = self
            item.tag = index
            item.state = row.isEnabled ? .on : .off
            if let note = row.note {
                // Kept enabled on purpose when it is only a permission that is
                // missing: clicking the row is how the user asks for it.
                item.attributedTitle = Self.titleWithNote(row.title, note: note)
                if case .unsupported = row.availability { item.isEnabled = false }
            }
            menu.addItem(item)
        }

        // Both are fixed in System Settings: a missing grant by granting it, a
        // grant that is not honoured by granting it anew (the action drops the
        // dead row first).
        let needsSettings: [PowerUpAvailability] = [
            .missingPermission(.accessibility), .permissionNotEffective(.accessibility),
        ]
        if rows.contains(where: { needsSettings.contains($0.availability) }) {
            let grant = NSMenuItem(
                title: "Otwórz Ustawienia systemowe → Dostępność…",
                action: #selector(grantAccessibility),
                keyEquivalent: "")
            grant.target = self
            menu.addItem(grant)
        }

        menu.addItem(.separator())

        let settings = NSMenuItem(
            title: "Ustawienia…",
            action: #selector(openSettings),
            keyEquivalent: ",")
        settings.target = self
        menu.addItem(settings)

        let quit = NSMenuItem(
            title: "Zakończ PowerUps",
            action: #selector(quit),
            keyEquivalent: "q")
        quit.target = self
        menu.addItem(quit)
    }

    // MARK: Actions

    @objc private func togglePowerUp(_ sender: NSMenuItem) {
        guard rows.indices.contains(sender.tag) else { return }
        let row = rows[sender.tag]
        onToggle?(row.id, !row.isEnabled)
    }

    @objc private func grantAccessibility() { onGrantAccessibility?() }
    @objc private func openSettings() { onRequestSettings?() }
    @objc private func quit() { onRequestQuit?() }

    // MARK: Drawing

    /// Title on one line, reason underneath in the smaller, dimmer face AppKit
    /// uses for secondary text everywhere else in the system.
    private static func titleWithNote(_ title: String, note: String) -> NSAttributedString {
        let result = NSMutableAttributedString(
            string: title,
            attributes: [.font: NSFont.menuFont(ofSize: 0)])
        result.append(
            NSAttributedString(
                string: "\n" + note,
                attributes: [
                    .font: NSFont.menuFont(ofSize: NSFont.smallSystemFontSize),
                    .foregroundColor: NSColor.secondaryLabelColor,
                ]))
        return result
    }
}
