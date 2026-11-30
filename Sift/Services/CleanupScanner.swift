import Foundation

actor CleanupScanner {
    static let folderCandidateLimit = 20_000

    private let fileManager = FileManager.default
    private let logExtensions: Set<String> = ["log", "ips", "crash", "diag"]
    private let downloadSuffixes = [".download", ".crdownload", ".part"]

    func scan(
        scope: CleanupScanScope,
        folder: URL?,
        categories: Set<CleanupCategory>,
        runningBundleIdentifiers: Set<String>,
        onActivity: (@Sendable (CleanupScanActivity) -> Void)? = nil,
        candidateLimit: Int = CleanupScanner.folderCandidateLimit
    ) async throws -> CleanupReport {
        switch scope {
        case .standardLocations:
            return try await scanStandardLocations(
                categories: categories,
                runningBundleIdentifiers: runningBundleIdentifiers,
                onActivity: onActivity
            )
        case .folder:
            guard let folder else {
                throw CleanupScanError.noFolderSelected
            }
            return try await scanFolder(
                folder,
                categories: categories,
                onActivity: onActivity,
                candidateLimit: candidateLimit
            )
        }
    }

    private func scanStandardLocations(
        categories: Set<CleanupCategory>,
        runningBundleIdentifiers: Set<String>,
        onActivity: (@Sendable (CleanupScanActivity) -> Void)?
    ) async throws -> CleanupReport {
        var items: [CleanableItem] = []
        let home = fileManager.homeDirectoryForCurrentUser

        if categories.contains(.caches) {
            onActivity?(.checking(.caches))
            try appendContainerItems(
                at: home.appendingPathComponent("Library/Caches"),
                category: .caches,
                excludedNames: runningBundleIdentifiers.union(["dev.modernamusement.sift.macos"]),
                to: &items
            )
        }

        if categories.contains(.logs) {
            onActivity?(.checking(.logs))
            for relative in ["Library/Logs", "Library/Logs/DiagnosticReports", "Library/Application Support/CrashReporter"] {
                try appendContainerItems(
                    at: home.appendingPathComponent(relative),
                    category: .logs,
                    excludedNames: ["dev.modernamusement.sift.macos"],
                    to: &items
                )
            }
        }

        if categories.contains(.brokenDownloads) {
            onActivity?(.checking(.brokenDownloads))
            for folder in ["Downloads", "Desktop"] {
                try appendBrokenDownloads(
                    at: home.appendingPathComponent(folder),
                    to: &items
                )
            }
        }

        if categories.contains(.diskImages) {
            onActivity?(.checking(.diskImages))
            let mounted = mountedDiskImagePaths()
            for folder in ["Downloads", "Desktop", "Documents"] {
                try appendDiskImages(
                    at: home.appendingPathComponent(folder),
                    excluding: mounted,
                    to: &items
                )
            }
        }

        onActivity?(.finishing)
        try Task.checkCancellation()
        return makeReport(items: items, wasTruncated: false, sourceFolder: nil)
    }

    private func scanFolder(
        _ folder: URL,
        categories: Set<CleanupCategory>,
        onActivity: (@Sendable (CleanupScanActivity) -> Void)?,
        candidateLimit: Int
    ) async throws -> CleanupReport {
        guard FileSafety.canScanFolder(folder) else {
            throw CleanupScanError.unsupportedFolder
        }

        var items: [CleanableItem] = []
        var wasTruncated = false
        let limit = max(1, candidateLimit)

        if categories.contains(.caches),
           folder.lastPathComponent.caseInsensitiveCompare("Caches") == .orderedSame {
            try appendCachesContents(at: folder, limit: limit, to: &items)
            onActivity?(.finishing)
            return makeReport(items: items, wasTruncated: items.count >= limit, sourceFolder: folder)
        }

        let mounted = categories.contains(.diskImages) ? mountedDiskImagePaths() : []
        let now = Date()
        let downloadCutoff = now.addingTimeInterval(-24 * 60 * 60)
        let diskImageCutoff = now.addingTimeInterval(-30 * 24 * 60 * 60)

        let result = try collectFolderItems(
            in: folder,
            categories: categories,
            mountedPaths: mounted,
            downloadCutoff: downloadCutoff,
            diskImageCutoff: diskImageCutoff,
            limit: limit,
            onActivity: onActivity
        )
        items = result.items
        wasTruncated = result.wasTruncated

        onActivity?(.finishing)
        try Task.checkCancellation()
        return makeReport(items: items, wasTruncated: wasTruncated, sourceFolder: folder)
    }

    private func collectFolderItems(
        in folder: URL,
        categories: Set<CleanupCategory>,
        mountedPaths: Set<String>,
        downloadCutoff: Date,
        diskImageCutoff: Date,
        limit: Int,
        onActivity: (@Sendable (CleanupScanActivity) -> Void)?
    ) throws -> (items: [CleanableItem], wasTruncated: Bool) {
        var items: [CleanableItem] = []
        var wasTruncated = false
        var examined = 0

        guard let enumerator = fileManager.enumerator(
            at: folder,
            includingPropertiesForKeys: FileSystem.resourceKeys,
            options: [.skipsHiddenFiles, .skipsPackageDescendants],
            errorHandler: { _, _ in true }
        ) else {
            return ([], false)
        }

        for case let url as URL in enumerator {
            try Task.checkCancellation()
            examined += 1
            if examined.isMultiple(of: 250) {
                onActivity?(.scanningFolder(examined))
            }

            guard let values = try? url.resourceValues(forKeys: Set(FileSystem.resourceKeys)) else { continue }
            if values.isSymbolicLink == true {
                if values.isDirectory == true { enumerator.skipDescendants() }
                continue
            }

            let modified = values.contentModificationDate ?? .distantPast

            if values.isDirectory == true {
                if categories.contains(.caches),
                   url.lastPathComponent.caseInsensitiveCompare("Caches") == .orderedSame {
                    let size = FileSystem.allocatedSize(of: url)
                    if size > 0 {
                        items.append(CleanableItem(
                            url: url,
                            category: .caches,
                            sizeBytes: size,
                            modifiedAt: modified
                        ))
                    }
                    enumerator.skipDescendants()
                }
                if items.count >= limit {
                    wasTruncated = true
                    break
                }
                continue
            }

            guard values.isRegularFile == true else { continue }
            let name = url.lastPathComponent
            let pathExtension = url.pathExtension.lowercased()
            let size = Int64(values.totalFileAllocatedSize ?? values.fileSize ?? 0)
            guard size > 0 else { continue }

            if categories.contains(.logs), logExtensions.contains(pathExtension) {
                items.append(CleanableItem(
                    url: url,
                    category: .logs,
                    sizeBytes: size,
                    modifiedAt: modified
                ))
            }

            if categories.contains(.brokenDownloads),
               downloadSuffixes.contains(where: { name.lowercased().hasSuffix($0) }),
               modified < downloadCutoff {
                items.append(CleanableItem(
                    url: url,
                    category: .brokenDownloads,
                    sizeBytes: size,
                    modifiedAt: modified
                ))
            }

            if categories.contains(.diskImages),
               pathExtension == "dmg",
               modified < diskImageCutoff,
               !mountedPaths.contains(url.standardizedFileURL.path) {
                items.append(CleanableItem(
                    url: url,
                    category: .diskImages,
                    sizeBytes: size,
                    modifiedAt: modified
                ))
            }

            if items.count >= limit {
                wasTruncated = true
                break
            }
        }

        return (items, wasTruncated)
    }

    private enum CleanupScanError: LocalizedError {
        case noFolderSelected
        case unsupportedFolder

        var errorDescription: String? {
            switch self {
            case .noFolderSelected: "Wähle zuerst einen Ordner aus."
            case .unsupportedFolder: "Dieser Ordner ist ein geschützter Systembereich. Wähle einen Benutzerordner, /Applications, /Library/Caches oder /Library/Logs."
            }
        }
    }

    private func appendCachesContents(at root: URL, limit: Int, to items: inout [CleanableItem]) throws {
        let children = try fileManager.contentsOfDirectory(
            at: root,
            includingPropertiesForKeys: FileSystem.resourceKeys,
            options: [.skipsHiddenFiles]
        )
        for url in children {
            try Task.checkCancellation()
            guard items.count < limit else { break }
            guard let values = try? url.resourceValues(forKeys: Set(FileSystem.resourceKeys)),
                  values.isSymbolicLink != true else { continue }
            let size = FileSystem.allocatedSize(of: url)
            guard size > 0 else { continue }
            items.append(CleanableItem(
                url: url,
                category: .caches,
                sizeBytes: size,
                modifiedAt: values.contentModificationDate ?? .distantPast
            ))
        }
    }

    private func makeReport(items: [CleanableItem], wasTruncated: Bool, sourceFolder: URL?) -> CleanupReport {
        let unique = Dictionary(grouping: items, by: \.id).compactMap { $0.value.first }
        return CleanupReport(
            items: unique.sorted { $0.sizeBytes > $1.sizeBytes },
            scannedAt: Date(),
            wasTruncated: wasTruncated,
            sourceFolder: sourceFolder
        )
    }

    private func appendContainerItems(
        at root: URL,
        category: CleanupCategory,
        excludedNames: Set<String>,
        to items: inout [CleanableItem]
    ) throws {
        guard fileManager.fileExists(atPath: root.path) else { return }
        let children = try fileManager.contentsOfDirectory(
            at: root,
            includingPropertiesForKeys: FileSystem.resourceKeys,
            options: [.skipsHiddenFiles]
        )
        for url in children {
            try Task.checkCancellation()
            let name = url.lastPathComponent
            let bundleLikeName = name.components(separatedBy: ".").prefix(3).joined(separator: ".")
            if excludedNames.contains(name) || excludedNames.contains(where: { name.hasPrefix($0) || bundleLikeName == $0 }) {
                continue
            }
            guard let values = try? url.resourceValues(forKeys: Set(FileSystem.resourceKeys)),
                  values.isSymbolicLink != true else { continue }
            let size = FileSystem.allocatedSize(of: url)
            guard size > 0 else { continue }
            items.append(CleanableItem(
                url: url,
                category: category,
                sizeBytes: size,
                modifiedAt: values.contentModificationDate ?? .distantPast
            ))
        }
    }

    private func appendBrokenDownloads(at root: URL, to items: inout [CleanableItem]) throws {
        guard fileManager.fileExists(atPath: root.path) else { return }
        let cutoff = Date().addingTimeInterval(-24 * 60 * 60)
        let children = try fileManager.contentsOfDirectory(
            at: root,
            includingPropertiesForKeys: FileSystem.resourceKeys,
            options: [.skipsHiddenFiles]
        )
        let suffixes = [".download", ".crdownload", ".part"]
        for url in children where suffixes.contains(where: { url.lastPathComponent.hasSuffix($0) }) {
            try Task.checkCancellation()
            guard let values = try? url.resourceValues(forKeys: Set(FileSystem.resourceKeys)),
                  values.isSymbolicLink != true,
                  (values.contentModificationDate ?? Date()) < cutoff else { continue }
            items.append(CleanableItem(
                url: url,
                category: .brokenDownloads,
                sizeBytes: FileSystem.allocatedSize(of: url),
                modifiedAt: values.contentModificationDate ?? .distantPast
            ))
        }
    }

    private func appendDiskImages(
        at root: URL,
        excluding mountedPaths: Set<String>,
        to items: inout [CleanableItem]
    ) throws {
        guard fileManager.fileExists(atPath: root.path) else { return }
        let cutoff = Date().addingTimeInterval(-30 * 24 * 60 * 60)
        try FileSystem.files(at: root) { url in
            guard url.pathExtension.lowercased() == "dmg",
                  !mountedPaths.contains(url.standardizedFileURL.path),
                  let values = try? url.resourceValues(forKeys: [.contentModificationDateKey]),
                  (values.contentModificationDate ?? Date()) < cutoff else { return }
            let size = FileSystem.allocatedSize(of: url)
            guard size > 0 else { return }
            items.append(CleanableItem(
                url: url,
                category: .diskImages,
                sizeBytes: size,
                modifiedAt: values.contentModificationDate ?? .distantPast
            ))
        }
        try Task.checkCancellation()
    }

    private func mountedDiskImagePaths() -> Set<String> {
        let process = Process()
        let output = Pipe()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/hdiutil")
        process.arguments = ["info", "-plist"]
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        do {
            try process.run()
        } catch {
            return []
        }
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              let images = plist["images"] as? [[String: Any]] else { return [] }
        return Set(images.compactMap { $0["image-path"] as? String }.map {
            URL(fileURLWithPath: $0).standardizedFileURL.path
        })
    }
}
