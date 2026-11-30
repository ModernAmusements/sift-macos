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

    func testVersionComparisonIgnoresPrereleaseSuffix() {
        XCTAssertTrue(VersionComparator.isNewer("0.1.1-beta", than: "0.1.0"))
        XCTAssertFalse(VersionComparator.isNewer("0.1.0-beta", than: "0.1.0"))
    }

    func testSiftReleaseParserSelectsNewestPublishedRelease() throws {
        let json = "[\(releaseJSON("v0.1.0-beta")), \(releaseJSON("v0.10.0-beta")), \(releaseJSON("v9.9.9", draft: true))]"
        let release = try XCTUnwrap(SiftReleaseParser.latest(from: Data(json.utf8)))
        XCTAssertEqual(release.version, "0.10.0-beta")
        XCTAssertEqual(release.tag, "v0.10.0-beta")
        XCTAssertTrue(release.isPrerelease)
        XCTAssertEqual(release.pageURL.absoluteString, "https://github.com/ModernAmusements/sift-macos/releases/tag/v0.10.0-beta")
    }

    func testSiftReleaseParserReturnsNilForOnlyDrafts() throws {
        let json = "[\(releaseJSON("v0.2.0", draft: true))]"
        XCTAssertNil(try SiftReleaseParser.latest(from: Data(json.utf8)))
    }

    func testSiftReleaseParserNormalizesTagPrefix() {
        XCTAssertEqual(SiftReleaseParser.normalizedVersion(from: "v0.1.0-beta"), "0.1.0-beta")
        XCTAssertEqual(SiftReleaseParser.normalizedVersion(from: "custom-0.2.0"), "0.2.0")
    }

    func testSiftUpdateServiceReportsAvailableRelease() async throws {
        let json = "[\(releaseJSON("v0.1.1-beta"))]"
        let service = SiftUpdateService { request in
            guard let url = request.url,
                  let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil) else {
                throw URLError(.badURL)
            }
            return (Data(json.utf8), response)
        }

        let result = try await service.check(currentVersion: "0.1.0")
        guard case .available(let current, let release) = result else {
            return XCTFail("Expected an available update")
        }
        XCTAssertEqual(current, "0.1.0")
        XCTAssertEqual(release.version, "0.1.1-beta")
    }

    func testSiftUpdateServiceReportsUpToDateForCurrentBeta() async throws {
        let json = "[\(releaseJSON("v0.1.0-beta"))]"
        let service = SiftUpdateService { request in
            guard let url = request.url,
                  let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil) else {
                throw URLError(.badURL)
            }
            return (Data(json.utf8), response)
        }

        let result = try await service.check(currentVersion: "0.1.0")
        guard case .upToDate(let current, let latest) = result else {
            return XCTFail("Expected the current version to be up to date")
        }
        XCTAssertEqual(current, "0.1.0")
        XCTAssertEqual(latest, "0.1.0-beta")
    }

    func testSiftUpdateServiceReportsHTTPFailure() async {
        let service = SiftUpdateService { request in
            guard let url = request.url,
                  let response = HTTPURLResponse(url: url, statusCode: 403, httpVersion: nil, headerFields: nil) else {
                throw URLError(.badURL)
            }
            return (Data(), response)
        }

        do {
            _ = try await service.check(currentVersion: "0.1.0")
            XCTFail("Expected an HTTP failure")
        } catch {
            XCTAssertEqual(error as? SiftUpdateError, .httpStatus(403))
        }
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

    func testFileSystemSkipsSymbolicLinkDirectories() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("SiftSymlinks-\(UUID().uuidString)")
        let real = root.appendingPathComponent("real")
        let link = root.appendingPathComponent("link")
        try FileManager.default.createDirectory(at: real, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        try Data("file".utf8).write(to: real.appendingPathComponent("inside.txt"))
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: real)

        var names: [String] = []
        try FileSystem.files(at: root) { names.append($0.lastPathComponent) }
        XCTAssertEqual(names.filter { $0 == "inside.txt" }.count, 1)
        XCTAssertFalse(names.contains("link"))
    }

    func testDuplicateScannerTruncatesAtCandidateLimit() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("SiftLimit-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        try Data("a".utf8).write(to: root.appendingPathComponent("a.txt"))
        try Data("bb".utf8).write(to: root.appendingPathComponent("b.txt"))
        try Data("ccc".utf8).write(to: root.appendingPathComponent("c.txt"))

        let result = try await DuplicateScanner().scan(root: root, mode: .exact, candidateLimit: 2)
        XCTAssertTrue(result.wasTruncated)
        XCTAssertEqual(result.candidateCount, 2)
        XCTAssertTrue(result.groups.isEmpty)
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

    private func releaseJSON(
        _ tag: String,
        prerelease: Bool = true,
        draft: Bool = false,
        publishedAt: String = "2026-11-29T07:51:58Z"
    ) -> String {
        """
        {
          "tag_name": "\(tag)",
          "name": "Sift \(tag)",
          "html_url": "https://github.com/ModernAmusements/sift-macos/releases/tag/\(tag)",
          "published_at": "\(publishedAt)",
          "prerelease": \(prerelease),
          "draft": \(draft)
        }
        """
    }
}
