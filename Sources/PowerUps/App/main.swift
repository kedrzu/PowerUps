import AppKit

// Built by hand rather than with the SwiftUI `App` lifecycle: we want explicit
// control over the activation policy and no implicit main window.

let application = NSApplication.shared
application.setActivationPolicy(.accessory)

// An accessory app gets no main menu for free, and without one Cmd-Q and Cmd-W
// do not work at all — a classic trap.
let mainMenu = NSMenu()
let appMenuItem = NSMenuItem()
mainMenu.addItem(appMenuItem)

let appMenu = NSMenu()
appMenu.addItem(withTitle: "O programie PowerUps",
                action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)),
                keyEquivalent: "")
appMenu.addItem(.separator())
appMenu.addItem(withTitle: "Zakończ PowerUps",
                action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
appMenuItem.submenu = appMenu

let windowMenuItem = NSMenuItem()
let windowMenu = NSMenu(title: "Okno")
windowMenu.addItem(withTitle: "Zamknij",
                   action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
windowMenuItem.submenu = windowMenu
mainMenu.addItem(windowMenuItem)

application.mainMenu = mainMenu

let delegate = AppDelegate()
application.delegate = delegate
application.run()
