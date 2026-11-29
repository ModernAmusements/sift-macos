import XCTest
@testable import Sift

final class SiftTests: XCTestCase {
    func testStorageSnapshotComputesUsedSpace() {
        let snapshot = StorageSnapshot(totalBytes: 1_000, freeBytes: 250)
        XCTAssertEqual(snapshot.usedBytes, 750)
        XCTAssertEqual(snapshot.usedFraction, 0.75, accuracy: 0.001)
    }

    func testStorageSnapshotNeverReturnsNegativeUsage() {
        let snapshot = StorageSnapshot(totalBytes: 100, freeBytes: 500)
        XCTAssertEqual(snapshot.usedBytes, 0)
        XCTAssertEqual(snapshot.usedFraction, 0)
    }

    func testVersionComparisonDetectsPatchUpdate() {
        XCTAssertTrue(VersionComparator.isNewer("2.4.1", than: "2.4.0"))
    }

    func testVersionComparisonHandlesMissingComponents() {
        XCTAssertTrue(VersionComparator.isNewer("2.4.1", than: "2.4"))
        XCTAssertFalse(VersionComparator.isNewer("2.4.0", than: "2.4"))
    }

    func testVersionComparisonRejectsOlderAndEqualVersions() {
        XCTAssertFalse(VersionComparator.isNewer("1.9.9", than: "2.0"))
        XCTAssertFalse(VersionComparator.isNewer("2.0", than: "2.0.0"))
    }

    func testVersionComparisonUsesNumericNotLexicalOrdering() {
        XCTAssertTrue(VersionComparator.isNewer("1.10.0", than: "1.9.9"))
    }

    func testLoginDisabledParserReadsEnabledAndDisabled() {
        let output = """
        \"com.example.disabled\" => disabled
        \"com.example.enabled\" => enabled
        \"com.example.bool\" => true
        \"com.example.zero\" => 0
        """
        let values = LoginDisabledParser.parse(output)
        XCTAssertEqual(values["com.example.disabled"], true)
        XCTAssertEqual(values["com.example.enabled"], false)
        XCTAssertEqual(values["com.example.bool"], true)
        XCTAssertEqual(values["com.example.zero"], false)
    }

    func testLoginDisabledParserIgnoresMalformedLines() {
        XCTAssertTrue(LoginDisabledParser.parse("not a state line").isEmpty)
    }

    func testFileSafetyProtectsRootAndHome() {
        XCTAssertFalse(FileSafety.canTrash(URL(fileURLWithPath: "/")))
        XCTAssertFalse(FileSafety.canTrash(FileManager.default.homeDirectoryForCurrentUser))
    }

    func testFileSafetyProtectsStandardUserFolders() {
        let home = FileManager.default.homeDirectoryForCurrentUser
        for name in ["Library", "Documents", "Downloads", "Desktop", "Pictures"] {
            XCTAssertFalse(FileSafety.canTrash(home.appendingPathComponent(name)))
        }
    }

    func testFileSafetyAllowsDisposableChild() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("SiftTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let file = root.appendingPathComponent("candidate.txt")
        try Data("safe".utf8).write(to: file)
        XCTAssertTrue(FileSafety.canTrash(file))
    }

    func testDuplicateScannerRequiresFullContentMatch() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("SiftDuplicates-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        try Data(repeating: 7, count: 4_096).write(to: root.appendingPathComponent("a.bin"))
        try Data(repeating: 7, count: 4_096).write(to: root.appendingPathComponent("b.bin"))
        try Data(repeating: 8, count: 4_096).write(to: root.appendingPathComponent("different.bin"))
        try Data(repeating: 7, count: 2_048).write(to: root.appendingPathComponent("unique-size.bin"))

        let result = try await DuplicateScanner().scan(root: root, mode: .exact)
        XCTAssertEqual(result.groups.count, 1)
        XCTAssertEqual(result.groups[0].files.count, 2)
        XCTAssertEqual(result.groups[0].redundantBytes, 4_096)
        XCTAssertEqual(result.groups[0].suggestedFileIDs.count, 1)
    }

    func testDuplicateScannerFindsNoDuplicatesForUniqueContents() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("SiftUnique-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        try Data("first".utf8).write(to: root.appendingPathComponent("a.txt"))
        try Data("other".utf8).write(to: root.appendingPathComponent("b.txt"))

        let result = try await DuplicateScanner().scan(root: root, mode: .exact)
        XCTAssertTrue(result.groups.isEmpty)
        XCTAssertEqual(result.candidateCount, 2)
    }

    func testLargeFileScannerUsesConfiguredThreshold() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("SiftLarge-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        try Data(repeating: 1, count: 10_000).write(to: root.appendingPathComponent("large.bin"))
        try Data(repeating: 1, count: 128).write(to: root.appendingPathComponent("small.bin"))
        var criteria = LargeFileCriteria()
        criteria.minimumBytes = 8_192
        criteria.oldFileMinimumBytes = .max
        let files = try await LargeFileScanner().scan(root: root, criteria: criteria)
        XCTAssertEqual(files.map(\.name), ["large.bin"])
    }

    func testCleanupTipsPrioritizeLowStorage() {
        let tips = CleanupTips.make(
            storage: StorageSnapshot(totalBytes: 1_000, freeBytes: 50),
            cleanup: nil,
            protectionCount: nil
        )
        XCTAssertEqual(tips.first?.id, "space")
        XCTAssertTrue(tips.count <= 3)
    }

    func testCleanupTipsUseLargestReportCategory() {
        let items = [
            CleanableItem(url: URL(fileURLWithPath: "/tmp/cache"), category: .caches, sizeBytes: 100, modifiedAt: Date()),
            CleanableItem(url: URL(fileURLWithPath: "/tmp/image.dmg"), category: .diskImages, sizeBytes: 900, modifiedAt: Date())
        ]
        let report = CleanupReport(items: items, scannedAt: Date())
        let tips = CleanupTips.make(storage: nil, cleanup: report, protectionCount: 0)
        XCTAssertTrue(tips.contains { $0.id == "largest" && $0.title.contains("DMG") })
    }
}
