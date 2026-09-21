import CoreGraphics
import Foundation

/// Typed reads out of a `CGWindowList` entry.
///
/// Worth its own file because of one trap. The entries come back as
/// `[String: Any]` holding `NSNumber`s, and `Any` does not convert between
/// numeric types on the way out: `entry[…] as? CGWindowID` fails for a boxed
/// `Int` even though the value fits, and fails *silently* — every window is
/// dropped and the feature simply does nothing. Going through `NSNumber` reads
/// the same value whatever width it was boxed at.
extension Dictionary where Key == String, Value == Any {

    func number(_ key: CFString) -> NSNumber? { self[key as String] as? NSNumber }

    func int(_ key: CFString) -> Int? { number(key)?.intValue }

    func pid(_ key: CFString) -> pid_t? { number(key)?.int32Value }

    func windowID(_ key: CFString) -> CGWindowID? { number(key)?.uint32Value }

    func string(_ key: CFString) -> String? { self[key as String] as? String }

    func rect(_ key: CFString) -> CGRect? {
        guard let dictionary = self[key as String] as? NSDictionary else { return nil }
        return CGRect(dictionaryRepresentation: dictionary as CFDictionary)
    }
}
