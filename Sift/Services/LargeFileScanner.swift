import Foundation

struct LargeFileCriteria: Sendable {
    var minimumBytes: Int64 = 100 * 1_000_000
    var oldFileMinimumBytes: Int64 = 1_000_000
    var unusedInterval: TimeInterval = 2 * 365 * 24 * 60 * 60
}

actor LargeFileScanner {
    func scan(root: URL, criteria: LargeFileCriteria) async throws -> [FileEntry] {
        var files: [FileEntry] = []
        let now = Date()
        try FileSystem.files(at: root) { url in
            guard let entry = FileSystem.entry(for: url) else { return }
            let lastUsed = entry.accessedAt ?? entry.modifiedAt
            let isLarge = entry.sizeBytes >= criteria.minimumBytes
            let isOld = entry.sizeBytes >= criteria.oldFileMinimumBytes
                && now.timeIntervalSince(lastUsed) >= criteria.unusedInterval
            if isLarge || isOld { files.append(entry) }
        }
        try Task.checkCancellation()
        return files.sorted { $0.sizeBytes > $1.sizeBytes }
    }
}
