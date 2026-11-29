import Foundation

actor DocumentVersionsService {
    func scan(root: URL) async throws -> [DocumentVersionItem] {
        var items: [DocumentVersionItem] = []
        try FileSystem.files(at: root) { url in
            let versions = NSFileVersion.otherVersionsOfItem(at: url) ?? []
            guard !versions.isEmpty else { return }
            let bytes = versions.reduce(Int64(0)) { partial, version in
                partial + FileSystem.allocatedSize(of: version.url)
            }
            items.append(DocumentVersionItem(url: url, versionCount: versions.count, sizeBytes: bytes))
        }
        try Task.checkCancellation()
        return items.sorted { $0.versionCount > $1.versionCount }
    }

    func removeVersions(for urls: [URL]) async -> (removed: Int, errors: [String]) {
        var removed = 0
        var errors: [String] = []
        for url in urls {
            let versions = NSFileVersion.otherVersionsOfItem(at: url) ?? []
            for version in versions {
                do {
                    try version.remove()
                    removed += 1
                } catch {
                    errors.append("\(url.lastPathComponent): \(error.localizedDescription)")
                }
            }
        }
        return (removed, errors)
    }
}
