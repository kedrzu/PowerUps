import XCTest

/// `Core/` is the part of PowerUps that can be reasoned about without a Mac
/// attached, and it stays that way only if something checks.
///
/// Elapse enforces the same rule by convention. Here it is worth a test: this
/// app's core exists specifically so the Mission Control logic can be exercised
/// without Mission Control, and the first `import AppKit` that slips in takes
/// that away silently.
final class CoreImportGuardTests: XCTestCase {

    private static let allowed: Set<String> = ["Foundation", "CoreGraphics"]

    func testCoreImportsNothingFromTheSystemUI() throws {
        let coreURL = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()      // PowerUpsTests
            .deletingLastPathComponent()      // Tests
            .deletingLastPathComponent()      // repo root
            .appendingPathComponent("Sources/PowerUps/Core")

        let files = try FileManager.default
            .subpathsOfDirectory(atPath: coreURL.path)
            .filter { $0.hasSuffix(".swift") }

        XCTAssertFalse(files.isEmpty, "nie znaleziono źródeł Core pod \(coreURL.path)")

        for file in files {
            let source = try String(contentsOf: coreURL.appendingPathComponent(file), encoding: .utf8)
            for line in source.split(separator: "\n", omittingEmptySubsequences: false) {
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                guard trimmed.hasPrefix("import ") else { continue }
                let module = String(trimmed.dropFirst("import ".count))
                    .trimmingCharacters(in: .whitespaces)
                XCTAssertTrue(Self.allowed.contains(module),
                              "Core/\(file) importuje \(module); dozwolone są tylko \(Self.allowed.sorted())")
            }
        }
    }
}
