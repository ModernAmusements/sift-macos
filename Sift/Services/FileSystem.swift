import Foundation

enum FileSystem {
    static let resourceKeys: [URLResourceKey] = [
        .isRegularFileKey,
        .isDirectoryKey,
        .isSymbolicLinkKey,
        .fileSizeKey,
        .totalFileAllocatedSizeKey,
        .contentModificationDateKey,
        .contentAccessDateKey,
        .isHiddenKey
    ]

    static func allocatedSize(of url: URL) -> Int64 {
        guard let values = try? url.resourceValues(forKeys: Set(resourceKeys)) else { return 0 }
        if values.isRegularFile == true {
            return Int64(values.totalFileAllocatedSize ?? values.fileSize ?? 0)
        }
        guard values.isDirectory == true, values.isSymbolicLink != true else { return 0 }
        guard let enumerator = FileManager.default.enumerator(
            at: url,
            includingPropertiesForKeys: resourceKeys,
            options: [.skipsHiddenFiles],
            errorHandler: { _, _ in true }
        ) else { return 0 }

        var total = 0
        for case let fileURL as URL in enumerator {
            if Task.isCancelled { break }
            if let values = try? fileURL.resourceValues(forKeys: [.isSymbolicLinkKey, .isDirectoryKey, .totalFileAllocatedSizeKey, .fileSizeKey]) {
                if values.isSymbolicLink == true {
                    if values.isDirectory == true { enumerator.skipDescendants() }
                    continue
                }
                total += values.totalFileAllocatedSize ?? values.fileSize ?? 0
            }
        }
        return Int64(total)
    }

    static func entry(for url: URL) -> FileEntry? {
        guard let values = try? url.resourceValues(forKeys: Set(resourceKeys)),
              values.isRegularFile == true else { return nil }
        return FileEntry(
            url: url,
            sizeBytes: Int64(values.totalFileAllocatedSize ?? values.fileSize ?? 0),
            modifiedAt: values.contentModificationDate ?? .distantPast,
            accessedAt: values.contentAccessDate
        )
    }

    static func files(
        at root: URL,
        skipPackages: Bool = true,
        includeHidden: Bool = false,
        body: (URL) throws -> Void
    ) throws {
        var options: FileManager.DirectoryEnumerationOptions = []
        if skipPackages { options.insert(.skipsPackageDescendants) }
        if !includeHidden { options.insert(.skipsHiddenFiles) }
        guard let enumerator = FileManager.default.enumerator(
            at: root,
            includingPropertiesForKeys: resourceKeys,
            options: options,
            errorHandler: { _, _ in true }
        ) else { return }
        for case let url as URL in enumerator {
            try Task.checkCancellation()
            let values = try url.resourceValues(forKeys: [.isRegularFileKey, .isDirectoryKey, .isSymbolicLinkKey])
            if values.isSymbolicLink == true {
                if values.isDirectory == true { enumerator.skipDescendants() }
                continue
            }
            if values.isRegularFile == true {
                try body(url)
            }
        }
    }
}

enum FileSafety {
    private static var protectedPaths: Set<String> {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        return [
            "/", "/System", "/Library", "/Applications", "/Users", "/usr", "/bin", "/sbin", "/private",
            home,
            home + "/Desktop", home + "/Documents", home + "/Downloads", home + "/Library",
            home + "/Movies", home + "/Music", home + "/Pictures", home + "/Applications"
        ]
    }

    static func canTrash(_ url: URL) -> Bool {
        let path = url.standardizedFileURL.resolvingSymlinksInPath().path
        guard path.hasPrefix("/"), !protectedPaths.contains(path) else { return false }
        let appPath = Bundle.main.bundleURL.standardizedFileURL.path
        return path != appPath && !appPath.hasPrefix(path + "/")
    }

    static func canScanFolder(_ url: URL) -> Bool {
        let path = url.standardizedFileURL.resolvingSymlinksInPath().path
        guard path.hasPrefix("/"), path != "/" else { return false }

        // /Applications is read-only during a scan and is useful for finding
        // leftover installers. Specific system caches/log folders are allowed
        // too; the rest of /Library stays protected.
        if path == "/Applications" || path.hasPrefix("/Applications/") {
            return true
        }
        let allowedLibraryFolders = [
            "/Library/Caches",
            "/Library/Logs",
            "/Library/Application Support/CrashReporter"
        ]
        if allowedLibraryFolders.contains(where: { path == $0 || path.hasPrefix($0 + "/") }) {
            return true
        }

        let blockedRoots = ["/System", "/Library", "/usr", "/bin", "/sbin", "/private", "/dev", "/cores"]
        return !blockedRoots.contains { blocked in
            path == blocked || path.hasPrefix(blocked + "/")
        }
    }

    static func scanFolderErrorMessage(for url: URL) -> String {
        "Der Ordner „\(url.path)“ ist ein geschützter Systembereich. Wähle einen Ordner in deinem Benutzerordner, in /Applications, /Library/Caches oder /Library/Logs."
    }
}

struct TrashResult: Sendable {
    var movedBytes: Int64 = 0
    var movedURLs: [URL] = []
    var errors: [String] = []
}

actor TrashService {
    func trash(
        _ items: [(url: URL, bytes: Int64)],
        onProgress: (@Sendable (Int, Int) -> Void)? = nil
    ) -> TrashResult {
        var result = TrashResult()
        for (index, item) in items.enumerated() {
            guard FileSafety.canTrash(item.url) else {
                result.errors.append("\(item.url.lastPathComponent): geschützter Ort")
                if index.isMultiple(of: 25) || index == items.count - 1 {
                    onProgress?(index + 1, items.count)
                }
                continue
            }
            do {
                _ = try FileManager.default.trashItem(at: item.url, resultingItemURL: nil)
                result.movedBytes += item.bytes
                result.movedURLs.append(item.url)
            } catch {
                result.errors.append("\(item.url.lastPathComponent): \(error.localizedDescription)")
            }
            if index.isMultiple(of: 25) || index == items.count - 1 {
                onProgress?(index + 1, items.count)
            }
        }
        if items.isEmpty { onProgress?(0, 0) }
        return result
    }
}
