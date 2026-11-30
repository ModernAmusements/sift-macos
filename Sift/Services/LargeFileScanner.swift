import Foundation

struct LargeFileCriteria: Sendable {
    var minimumBytes: Int64 = 100 * 1_000_000
    var maximumBytes: Int64?
    var oldFileMinimumBytes: Int64 = 1_000_000
    var unusedInterval: TimeInterval = 2 * 365 * 24 * 60 * 60
    var includesOldSmallFiles = true
}

struct LargeFileScanResult: Sendable {
    let files: [FileEntry]
    let candidateCount: Int
    let wasTruncated: Bool
}

actor LargeFileScanner {
    static let candidateLimit = 100_000

    private struct ScanLimitReached: Error {}

    func scan(
        root: URL,
        criteria: LargeFileCriteria,
        candidateLimit: Int = LargeFileScanner.candidateLimit,
        onProgress: (@Sendable (Int) -> Void)? = nil
    ) async throws -> LargeFileScanResult {
        var files: [FileEntry] = []
        var count = 0
        var examined = 0
        var wasTruncated = false
        let limit = max(1, candidateLimit)
        let now = Date()

        do {
            try FileSystem.files(at: root) { url in
                examined += 1
                if examined.isMultiple(of: 250) {
                    onProgress?(examined)
                }
                guard let entry = FileSystem.entry(for: url), entry.sizeBytes > 0 else { return }
                if let maximum = criteria.maximumBytes, entry.sizeBytes > maximum { return }

                let isLarge = entry.sizeBytes >= criteria.minimumBytes
                let isOld = criteria.includesOldSmallFiles
                    && entry.sizeBytes >= criteria.oldFileMinimumBytes
                    && now.timeIntervalSince(entry.accessedAt ?? entry.modifiedAt) >= criteria.unusedInterval
                guard isLarge || isOld else { return }

                if count >= limit { throw ScanLimitReached() }
                files.append(entry)
                count += 1
            }
        } catch is ScanLimitReached {
            wasTruncated = true
        }

        try Task.checkCancellation()
        return LargeFileScanResult(
            files: files.sorted { $0.sizeBytes > $1.sizeBytes },
            candidateCount: count,
            wasTruncated: wasTruncated
        )
    }
}
