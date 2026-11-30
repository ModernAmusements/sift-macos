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
    func analyze(
        onProgress: (@Sendable (StorageAnalysisProgress) -> Void)? = nil
    ) async throws -> StorageOverviewReport {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let categories = StorageCategory.allCases
        var measurements: [StorageMeasurement] = []

        for (index, category) in categories.enumerated() {
            try Task.checkCancellation()
            onProgress?(StorageAnalysisProgress(
                title: "\(category.title) werden gemessen …",
                index: index + 1,
                total: categories.count
            ))

            measurements.append(Self.measure(category: category, home: home))
        }

        try Task.checkCancellation()
        onProgress?(StorageAnalysisProgress(
            title: "Speicherwerte werden zusammengeführt …",
            index: categories.count,
            total: categories.count
        ))

        guard let snapshot = await DiskSpaceService.snapshot() else {
            throw StorageOverviewError.volumeUnavailable
        }

        return StorageOverviewReport(
            measurements: measurements.sorted { $0.bytes > $1.bytes },
            totalBytes: snapshot.totalBytes,
            usedBytes: snapshot.usedBytes,
            freeBytes: snapshot.freeBytes,
            scannedAt: Date()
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
            bytes += FileSystem.allocatedSize(of: url)
        }
        return StorageMeasurement(category: category, bytes: bytes, isReadable: readable)
    }
}
