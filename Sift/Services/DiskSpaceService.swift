import Foundation

enum DiskSpaceService {
    static func snapshot() async -> StorageSnapshot? {
        await Task.detached(priority: .utility) {
            let home = FileManager.default.homeDirectoryForCurrentUser
            guard let values = try? home.resourceValues(forKeys: [
                .volumeTotalCapacityKey,
                .volumeAvailableCapacityForImportantUsageKey,
                .volumeAvailableCapacityKey
            ]), let total = values.volumeTotalCapacity else { return nil }
            let available: Int64
            if let important = values.volumeAvailableCapacityForImportantUsage {
                available = Int64(important)
            } else {
                available = Int64(values.volumeAvailableCapacity ?? 0)
            }
            return StorageSnapshot(totalBytes: Int64(total), freeBytes: available)
        }.value
    }
}
