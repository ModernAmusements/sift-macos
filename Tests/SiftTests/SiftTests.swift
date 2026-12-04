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

    func testFileSafetyAllowsUserFoldersButBlocksSystemRoots() throws {
        XCTAssertFalse(FileSafety.canScanFolder(URL(fileURLWithPath: "/")))
        XCTAssertFalse(FileSafety.canScanFolder(URL(fileURLWithPath: "/System")))
        XCTAssertTrue(FileSafety.canScanFolder(URL(fileURLWithPath: "/Applications")))
        XCTAssertTrue(FileSafety.canScanFolder(URL(fileURLWithPath: "/Library")))
        XCTAssertTrue(FileSafety.canScanFolder(URL(fileURLWithPath: "/Library/Caches")))
        XCTAssertTrue(FileSafety.canScanFolder(URL(fileURLWithPath: "/Library/Developer/CoreSimulator")))
        XCTAssertFalse(FileSafety.canScanFolder(URL(fileURLWithPath: "/usr/local")))

        let root = FileManager.default.temporaryDirectory.appendingPathComponent("SiftScan-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        XCTAssertTrue(FileSafety.canScanFolder(root))
    }

    func testCleanupScannerFindsCandidatesInSingleFolder() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("SiftFolderScan-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let caches = root.appendingPathComponent("Caches")
        try FileManager.default.createDirectory(at: caches, withIntermediateDirectories: true)
        try Data(repeating: 1, count: 2_048).write(to: caches.appendingPathComponent("blob.bin"))
        try Data("log".utf8).write(to: root.appendingPathComponent("session.log"))
        try Data("partial".utf8).write(to: root.appendingPathComponent("movie.download"))
        try Data(repeating: 2, count: 4_096).write(to: root.appendingPathComponent("old.dmg"))
        try Data(repeating: 3, count: 4_096).write(to: root.appendingPathComponent("recent.dmg"))
        try Data("notes".utf8).write(to: root.appendingPathComponent("notes.txt"))

        let oldDownload = Date().addingTimeInterval(-3 * 24 * 60 * 60)
        try FileManager.default.setAttributes([.modificationDate: oldDownload], ofItemAtPath: root.appendingPathComponent("movie.download").path)
        let oldImage = Date().addingTimeInterval(-40 * 24 * 60 * 60)
        try FileManager.default.setAttributes([.modificationDate: oldImage], ofItemAtPath: root.appendingPathComponent("old.dmg").path)
        try FileManager.default.setAttributes([.modificationDate: oldImage], ofItemAtPath: root.appendingPathComponent("recent.dmg").path)
        try FileManager.default.setAttributes([.modificationDate: Date()], ofItemAtPath: root.appendingPathComponent("recent.dmg").path)

        let report = try await CleanupScanner().scan(
            scope: .folder,
            folder: root,
            categories: Set(CleanupCategory.allCases),
            runningBundleIdentifiers: []
        )

        let names = Set(report.items.map(\.name))
        XCTAssertTrue(names.contains("Caches"))
        XCTAssertTrue(names.contains("session.log"))
        XCTAssertTrue(names.contains("movie.download"))
        XCTAssertTrue(names.contains("old.dmg"))
        XCTAssertFalse(names.contains("recent.dmg"))
        XCTAssertFalse(names.contains("notes.txt"))
        XCTAssertEqual(Set(report.items.map(\.category)), [.caches, .logs, .brokenDownloads, .diskImages])
        XCTAssertFalse(report.wasTruncated)
    }

    func testCleanupScannerFolderLimitTruncates() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("SiftFolderLimit-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        for name in ["a.log", "b.log", "c.log"] {
            try Data("log".utf8).write(to: root.appendingPathComponent(name))
        }

        let report = try await CleanupScanner().scan(
            scope: .folder,
            folder: root,
            categories: [.logs],
            runningBundleIdentifiers: [],
            candidateLimit: 2
        )
        XCTAssertTrue(report.wasTruncated)
        XCTAssertEqual(report.items.count, 2)
    }

    func testCleanupScannerRefusesSystemFolder() async {
        do {
            _ = try await CleanupScanner().scan(
                scope: .folder,
                folder: URL(fileURLWithPath: "/System"),
                categories: Set(CleanupCategory.allCases),
                runningBundleIdentifiers: []
            )
            XCTFail("Expected the system folder to be refused")
        } catch {
            XCTAssertNotNil(error.localizedDescription)
        }
    }

    func testAllocatedSizeCanIncludeHiddenFiles() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("SiftHidden-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        try Data(repeating: 1, count: 8_192).write(to: root.appendingPathComponent("visible.bin"))
        try Data(repeating: 2, count: 8_192).write(to: root.appendingPathComponent(".hidden.bin"))

        let withoutHidden = FileSystem.allocatedSize(of: root)
        let withHidden = FileSystem.allocatedSize(of: root, includeHidden: true)
        XCTAssertGreaterThan(withHidden, withoutHidden)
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
        let result = try await LargeFileScanner().scan(root: root, criteria: criteria)
        XCTAssertEqual(result.files.map(\.name), ["large.bin"])
        XCTAssertFalse(result.wasTruncated)
    }

    func testLargeFileScannerRespectsMaximumBytes() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("SiftSmall-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        try Data(repeating: 1, count: 10_000).write(to: root.appendingPathComponent("large.bin"))
        try Data(repeating: 2, count: 128).write(to: root.appendingPathComponent("small.bin"))
        var criteria = LargeFileCriteria()
        criteria.minimumBytes = 0
        criteria.maximumBytes = 8_192
        criteria.includesOldSmallFiles = false
        let result = try await LargeFileScanner().scan(root: root, criteria: criteria)
        XCTAssertEqual(result.files.map(\.name), ["small.bin"])
    }

    func testLargeFileScannerFolderModeListsImmediateDirectories() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("SiftFolders-\(UUID().uuidString)")
        let large = root.appendingPathComponent("Large")
        let small = root.appendingPathComponent("Small")
        try FileManager.default.createDirectory(at: large, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: small, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        try Data(repeating: 1, count: 4_096).write(to: large.appendingPathComponent("payload.bin"))
        try Data(repeating: 2, count: 128).write(to: small.appendingPathComponent("payload.bin"))
        try Data("file".utf8).write(to: root.appendingPathComponent("single.txt"))
        try FileManager.default.createSymbolicLink(at: root.appendingPathComponent("link"), withDestinationURL: large)

        let result = try await LargeFileScanner().scanFolders(root: root)
        XCTAssertEqual(result.folders.map(\.name), ["Large", "Small"])
        XCTAssertTrue(result.folders.allSatisfy(\.isDirectory))
        XCTAssertFalse(result.wasTruncated)
    }

    func testLargeFileScannerFolderModeRespectsLimit() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("SiftFolderLimit-\(UUID().uuidString)")
        for name in ["A", "B"] {
            let folder = root.appendingPathComponent(name)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try Data(repeating: 1, count: 512).write(to: folder.appendingPathComponent("data.bin"))
        }
        defer { try? FileManager.default.removeItem(at: root) }

        let result = try await LargeFileScanner().scanFolders(root: root, folderLimit: 1)
        XCTAssertEqual(result.folders.count, 1)
        XCTAssertTrue(result.wasTruncated)
    }

    func testLargeFileScannerTruncatesAtCandidateLimit() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("SiftLargeLimit-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        for name in ["a.bin", "b.bin", "c.bin"] {
            try Data(repeating: 1, count: 128).write(to: root.appendingPathComponent(name))
        }
        var criteria = LargeFileCriteria()
        criteria.minimumBytes = 0
        criteria.maximumBytes = nil
        criteria.includesOldSmallFiles = false
        let result = try await LargeFileScanner().scan(root: root, criteria: criteria, candidateLimit: 2)
        XCTAssertTrue(result.wasTruncated)
        XCTAssertEqual(result.candidateCount, 2)
        XCTAssertEqual(result.files.count, 2)
    }

    func testLargeFileSortOrders() {
        let now = Date()
        let files = [
            FileEntry(url: URL(fileURLWithPath: "/tmp/b.txt"), sizeBytes: 200, modifiedAt: now.addingTimeInterval(-100), accessedAt: nil),
            FileEntry(url: URL(fileURLWithPath: "/tmp/a.txt"), sizeBytes: 100, modifiedAt: now, accessedAt: nil),
            FileEntry(url: URL(fileURLWithPath: "/tmp/c.txt"), sizeBytes: 300, modifiedAt: now.addingTimeInterval(-200), accessedAt: nil),
        ]

        XCTAssertEqual(LargeFilesViewModel.sorted(files, by: .sizeDescending).map(\.name), ["c.txt", "b.txt", "a.txt"])
        XCTAssertEqual(LargeFilesViewModel.sorted(files, by: .sizeAscending).map(\.name), ["a.txt", "b.txt", "c.txt"])
        XCTAssertEqual(LargeFilesViewModel.sorted(files, by: .name).map(\.name), ["a.txt", "b.txt", "c.txt"])
        XCTAssertEqual(LargeFilesViewModel.sorted(files, by: .newest).map(\.name), ["a.txt", "b.txt", "c.txt"])
        XCTAssertEqual(LargeFilesViewModel.sorted(files, by: .oldest).map(\.name), ["c.txt", "b.txt", "a.txt"])
    }

    func testFileTypeCategoryClassifiesCommonExtensions() {
        func category(_ name: String) -> FileTypeCategory {
            FileTypeCategory.category(for: URL(fileURLWithPath: "/tmp/\(name)"))
        }
        XCTAssertEqual(category("report.pdf"), .documents)
        XCTAssertEqual(category("photo.jpg"), .images)
        XCTAssertEqual(category("movie.mp4"), .video)
        XCTAssertEqual(category("song.mp3"), .audio)
        XCTAssertEqual(category("archive.zip"), .archives)
        XCTAssertEqual(category("code.swift"), .code)
        XCTAssertEqual(category("unknown.zzz"), .other)
    }

    func testFileResultFilterMatchesTypeSizeAgeAndName() {
        let now = Date()
        let old = now.addingTimeInterval(-400 * 24 * 60 * 60)
        let files = [
            FileEntry(url: URL(fileURLWithPath: "/tmp/report.pdf"), sizeBytes: 2_000_000, modifiedAt: old, accessedAt: nil),
            FileEntry(url: URL(fileURLWithPath: "/tmp/photo.jpg"), sizeBytes: 20_000_000, modifiedAt: now, accessedAt: nil),
            FileEntry(url: URL(fileURLWithPath: "/tmp/archive.zip"), sizeBytes: 200_000_000, modifiedAt: old, accessedAt: nil)
        ]
        var filter = FileResultFilter()
        filter.types = [.documents]
        filter.searchText = "rep"
        filter.size = .small
        filter.age = .year1
        let result = filter.apply(to: files, now: now)
        XCTAssertEqual(result.map(\.name), ["report.pdf"])
        XCTAssertTrue(FileSizeFilter.medium.matches(10_000_000))
        XCTAssertTrue(FileSizeFilter.large.matches(100_000_000))

        var folderFilter = FileResultFilter()
        folderFilter.folder = "Projects"
        let folders = [
            files[0].id: "Projects",
            files[1].id: "Photos",
            files[2].id: "Archive"
        ]
        XCTAssertEqual(
            folderFilter.apply(to: files, foldersByID: folders, now: now).map(\.name),
            ["report.pdf"]
        )
    }

    func testFileFolderNameUsesTopLevelComponent() {
        let root = URL(fileURLWithPath: "/tmp/Documents")
        func entry(_ path: String) -> FileEntry {
            FileEntry(url: URL(fileURLWithPath: path), sizeBytes: 1_000, modifiedAt: Date(), accessedAt: nil)
        }
        XCTAssertEqual(FileFolderName.topLevel(for: entry("/tmp/Documents/Projects/a.pdf"), root: root), "Projects")
        XCTAssertEqual(FileFolderName.topLevel(for: entry("/tmp/Documents/Projects/2026/a.pdf"), root: root), "Projects")
        XCTAssertEqual(FileFolderName.topLevel(for: entry("/tmp/Documents/root.txt"), root: root), "Direkt im Ordner")
    }

    func testStorageOverviewReportComputesMeasuredAndResidualBytes() {
        let measurements = [
            StorageMeasurement(category: .documents, bytes: 2_000, isReadable: true),
            StorageMeasurement(category: .downloads, bytes: 500, isReadable: true)
        ]
        let report = StorageOverviewReport(
            measurements: measurements,
            totalBytes: 10_000,
            usedBytes: 6_000,
            freeBytes: 4_000,
            scannedAt: Date()
        )
        XCTAssertEqual(report.measuredBytes, 2_500)
        XCTAssertEqual(report.residualBytes, 3_500)
        XCTAssertEqual(report.scaleBytes, 6_000)
        XCTAssertEqual(report.usedFraction, 0.6, accuracy: 0.001)
    }

    func testStorageOverviewReportAccountsForExtraHomeFoldersAndOverlap() {
        let measurements = [
            StorageMeasurement(category: .documents, bytes: 5_000, isReadable: true)
        ]
        let extras = [
            StorageExtraItem(url: URL(fileURLWithPath: "/Users/example/X-Plane 12"), bytes: 3_000, isDirectory: true),
            StorageExtraItem(url: URL(fileURLWithPath: "/Users/example/.lmstudio"), bytes: 1_500, isDirectory: true)
        ]
        let report = StorageOverviewReport(
            measurements: measurements,
            totalBytes: 20_000,
            usedBytes: 8_000,
            freeBytes: 12_000,
            scannedAt: Date(),
            extras: extras
        )
        XCTAssertEqual(report.measuredBytes, 9_500)
        XCTAssertEqual(report.residualBytes, 0)
        XCTAssertEqual(report.overlapBytes, 1_500)
    }

    func testStorageOverviewKeepsTemporaryDataOutOfTheMeasuredSum() {
        let measurements = [
            StorageMeasurement(category: .documents, bytes: 2_000, isReadable: true),
            StorageMeasurement(category: .temporaryData, bytes: 900_000, isReadable: true)
        ]
        let report = StorageOverviewReport(
            measurements: measurements,
            totalBytes: 10_000,
            usedBytes: 5_000,
            freeBytes: 5_000,
            scannedAt: Date()
        )
        XCTAssertEqual(report.measuredBytes, 2_000)
        XCTAssertEqual(report.residualBytes, 3_000)
        XCTAssertEqual(report.temporaryMeasurement?.bytes, 900_000)
        XCTAssertEqual(report.overlapBytes, 0)
    }

    func testStorageOverviewReportClampsResidualAndScale() {
        let measurements = [
            StorageMeasurement(category: .pictures, bytes: 8_000, isReadable: true)
        ]
        let report = StorageOverviewReport(
            measurements: measurements,
            totalBytes: 10_000,
            usedBytes: 1_000,
            freeBytes: 9_000,
            scannedAt: Date()
        )
        XCTAssertEqual(report.residualBytes, 0)
        XCTAssertEqual(report.scaleBytes, 8_000)
    }

    func testStorageCategoryMapsExpectedFoldersAndDestinations() {
        let home = URL(fileURLWithPath: "/Users/example")
        XCTAssertEqual(
            StorageCategory.caches.urls(home: home).map(\.path),
            ["/Users/example/Library/Caches"]
        )
        XCTAssertEqual(
            StorageCategory.applications.urls(home: home).map(\.path),
            ["/Applications", "/Users/example/Applications"]
        )
        XCTAssertEqual(StorageCategory.caches.destination, .cleanup)
        XCTAssertEqual(StorageCategory.documents.destination, .largeFiles)
        XCTAssertEqual(StorageCategory.trash.destination, .finder)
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
