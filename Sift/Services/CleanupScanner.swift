import Foundation

actor CleanupScanner {
    private let fileManager = FileManager.default

    func scan(
        categories: Set<CleanupCategory>,
        runningBundleIdentifiers: Set<String>
    ) async throws -> CleanupReport {
        var items: [CleanableItem] = []
        let home = fileManager.homeDirectoryForCurrentUser

        if categories.contains(.caches) {
            try appendContainerItems(
                at: home.appendingPathComponent("Library/Caches"),
                category: .caches,
                excludedNames: runningBundleIdentifiers.union(["dev.modernamusement.sift.macos"]),
                to: &items
            )
        }

        if categories.contains(.logs) {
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
            for folder in ["Downloads", "Desktop"] {
                try appendBrokenDownloads(
                    at: home.appendingPathComponent(folder),
                    to: &items
                )
            }
        }

        if categories.contains(.diskImages) {
            let mounted = mountedDiskImagePaths()
            for folder in ["Downloads", "Desktop", "Documents"] {
                try appendDiskImages(
                    at: home.appendingPathComponent(folder),
                    excluding: mounted,
                    to: &items
                )
            }
        }

        try Task.checkCancellation()
        let unique = Dictionary(grouping: items, by: \.id).compactMap { $0.value.first }
        return CleanupReport(
            items: unique.sorted { $0.sizeBytes > $1.sizeBytes },
            scannedAt: Date()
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
