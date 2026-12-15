import Foundation

/// Lists the few places in an app bundle where a browser engine shows itself,
/// for `WebEngineSignature` to judge.
///
/// Shallow on purpose: `Contents/Frameworks`, the `Helpers` of each framework
/// version (Chrome, Arc), and `Contents/MacOS` (Firefox). A handful of directory
/// reads per app, once per launch of PowerUps.
enum WebEngineInspector {

    static func usesWebEngine(bundleURL: URL) -> Bool {
        let contents = bundleURL.appendingPathComponent("Contents")
        let frameworks = contents.appendingPathComponent("Frameworks")

        var paths = list(frameworks) + list(contents.appendingPathComponent("MacOS"))
        for framework in list(frameworks) where framework.hasSuffix(".framework") {
            let versions = frameworks.appendingPathComponent(framework).appendingPathComponent("Versions")
            for version in list(versions) where version != "Current" {
                paths += list(versions.appendingPathComponent(version).appendingPathComponent("Helpers"))
            }
        }
        return WebEngineSignature.matches(paths)
    }

    private static func list(_ url: URL) -> [String] {
        (try? FileManager.default.contentsOfDirectory(atPath: url.path)) ?? []
    }
}
