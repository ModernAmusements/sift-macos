import Foundation

enum StorageOverviewError: LocalizedError {
    case volumeUnavailable

    var errorDescription: String? {
        switch self {
        case .volumeUnavailable:
            "Der belegte Speicher des Startvolumes konnte nicht gelesen werden."
        }
    }
}

actor StorageOverviewService {
    private static let extraLimit = 6

    func analyze(
        onProgress: (@Sendable (StorageAnalysisProgress) -> Void)? = nil
    ) async throws -> StorageOverviewReport {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let categories = StorageCategory.allCases
        let extras = Self.extraCandidates(home: home)
        let total = categories.count + extras.count

        var measurements: [StorageMeasurement] = []
        for (index, category) in categories.enumerated() {
            try Task.checkCancellation()
            onProgress?(StorageAnalysisProgress(
                title: "\(category.title) werden gemessen …",
                index: index + 1,
                total: total
            ))
            measurements.append(Self.measure(category: category, home: home))
        }

        var extraItems: [StorageExtraItem] = []
        for (index, candidate) in extras.enumerated() {
            try Task.checkCancellation()
            onProgress?(StorageAnalysisProgress(
                title: "\(candidate.lastPathComponent) wird gemessen …",
                index: categories.count + index + 1,
                total: total
            ))
            let size = FileSystem.allocatedSize(of: candidate, includeHidden: true)
            guard size > 0 else { continue }
            let values = try? candidate.resourceValues(forKeys: Set([URLResourceKey.isDirectoryKey]))
            extraItems.append(StorageExtraItem(
                url: candidate,
                bytes: size,
                isDirectory: values?.isDirectory == true
            ))
        }

        try Task.checkCancellation()
        onProgress?(StorageAnalysisProgress(
            title: "Speicherwerte werden zusammengeführt …",
            index: total,
            total: total
        ))

        guard let snapshot = await DiskSpaceService.snapshot() else {
            throw StorageOverviewError.volumeUnavailable
        }

        return StorageOverviewReport(
            measurements: measurements.sorted { $0.bytes > $1.bytes },
            totalBytes: snapshot.totalBytes,
            usedBytes: snapshot.usedBytes,
            freeBytes: snapshot.freeBytes,
            scannedAt: Date(),
            extras: extraItems.sorted { $0.bytes > $1.bytes }.prefix(Self.extraLimit).map { $0 }
        )
    }

    private nonisolated static func measure(category: StorageCategory, home: URL) -> StorageMeasurement {
        var bytes: Int64 = 0
        var readable = false
        for url in category.urls(home: home) {
            guard !Task.isCancelled else { break }
            guard FileManager.default.fileExists(atPath: url.path) else { continue }
            if FileManager.default.isReadableFile(atPath: url.path) {
                readable = true
            }
            bytes += FileSystem.allocatedSize(of: url, includeHidden: true)
        }
        return StorageMeasurement(category: category, bytes: bytes, isReadable: readable)
    }

    private nonisolated static func extraCandidates(home: URL) -> [URL] {
        let alreadyCounted: Set<String> = [
            "Desktop", "Documents", "Downloads", "Pictures", "Music", "Movies",
            "Library", "Applications", ".Trash"
        ]
        let children = (try? FileManager.default.contentsOfDirectory(
            at: home,
            includingPropertiesForKeys: [.isDirectoryKey, .isSymbolicLinkKey],
            options: []
        )) ?? []

        return children.filter { url in
            guard !alreadyCounted.contains(url.lastPathComponent) else { return false }
            let values = try? url.resourceValues(forKeys: [.isSymbolicLinkKey])
            return values?.isSymbolicLink != true
        }
    }
}
