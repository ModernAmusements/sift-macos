import Foundation

actor ApplicationService {
    func installedApplications() async throws -> [InstalledApp] {
        let fileManager = FileManager.default
        let roots = [
            URL(fileURLWithPath: "/Applications"),
            fileManager.homeDirectoryForCurrentUser.appendingPathComponent("Applications")
        ]
        var apps: [InstalledApp] = []
        for root in roots where fileManager.fileExists(atPath: root.path) {
            guard let enumerator = fileManager.enumerator(
                at: root,
                includingPropertiesForKeys: FileSystem.resourceKeys,
                options: [.skipsHiddenFiles, .skipsPackageDescendants],
                errorHandler: { _, _ in true }
            ) else { continue }
            let urls = enumerator.allObjects.compactMap { $0 as? URL }
            for url in urls {
                try Task.checkCancellation()
                guard url.pathExtension == "app" else { continue }
                guard let bundle = Bundle(url: url),
                      let identifier = bundle.bundleIdentifier else { continue }
                let info = bundle.infoDictionary ?? [:]
                let name = (info["CFBundleDisplayName"] as? String)
                    ?? (info["CFBundleName"] as? String)
                    ?? url.deletingPathExtension().lastPathComponent
                let version = (info["CFBundleShortVersionString"] as? String)
                    ?? (info["CFBundleVersion"] as? String)
                    ?? "Unbekannt"
                let receipt = url.appendingPathComponent("Contents/_MASReceipt/receipt")
                apps.append(InstalledApp(
                    url: url,
                    name: name,
                    bundleIdentifier: identifier,
                    version: version,
                    sizeBytes: FileSystem.allocatedSize(of: url),
                    hasAppStoreReceipt: fileManager.fileExists(atPath: receipt.path)
                ))
            }
        }
        let unique = Dictionary(grouping: apps, by: \.id).compactMap { $0.value.first }
        return unique.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    func relatedFiles(for app: InstalledApp) async -> [RelatedAppFile] {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let id = app.bundleIdentifier
        let candidates = [
            "Library/Caches/\(id)",
            "Library/Application Support/\(id)",
            "Library/Logs/\(id)",
            "Library/Preferences/\(id).plist",
            "Library/Saved Application State/\(id).savedState",
            "Library/HTTPStorages/\(id)",
            "Library/WebKit/\(id)",
            "Library/Containers/\(id)"
        ]
        return candidates.compactMap { relative in
            let url = home.appendingPathComponent(relative)
            guard FileManager.default.fileExists(atPath: url.path) else { return nil }
            return RelatedAppFile(url: url, sizeBytes: FileSystem.allocatedSize(of: url))
        }
    }
}

enum VersionComparator {
    static func isNewer(_ candidate: String, than current: String) -> Bool {
        let lhs = components(candidate)
        let rhs = components(current)
        for index in 0..<max(lhs.count, rhs.count) {
            let a = index < lhs.count ? lhs[index] : 0
            let b = index < rhs.count ? rhs[index] : 0
            if a != b { return a > b }
        }
        return false
    }

    private static func components(_ version: String) -> [Int] {
        version.split(whereSeparator: { !$0.isNumber }).compactMap { Int($0) }
    }
}
