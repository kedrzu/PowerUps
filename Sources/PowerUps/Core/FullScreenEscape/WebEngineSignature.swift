import Foundation

/// Recognises apps built on a browser engine — Chromium (Chrome, Arc, Electron,
/// CEF) and Gecko (Firefox, Zen) — from the shape of their bundle.
///
/// These apps are left alone, and it costs nothing. Measured on macOS 26.7.3:
/// Chrome, Slack and Linear all swallow Escape in native full screen, so the
/// AppKit default this power-up undoes never fires in them. When their window
/// *does* leave full screen on Escape, it is a web page's element full screen
/// (a YouTube video) ending — Chrome turns the whole window full screen for
/// that — and putting the window back would trap the user in a full-screen
/// browser they never asked for.
///
/// Matched on files, not bundle identifiers: every Chromium app ships a
/// `… Helper (Renderer).app` and every Gecko app a `XUL` library, whatever it
/// is called, so a new Electron app needs no list update.
enum WebEngineSignature {

    /// - Parameter paths: entries of the bundle's `Contents` directory tree, in any
    ///   form; only the last path component is looked at.
    static func matches(_ paths: [String]) -> Bool {
        paths.contains { path in
            let name = (path as NSString).lastPathComponent
            return name.hasSuffix(" Helper (Renderer).app") || name == "XUL"
        }
    }
}
