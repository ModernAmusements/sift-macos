import Foundation

struct StorageSnapshot: Equatable, Sendable {
    let totalBytes: Int64
    let freeBytes: Int64

    var usedBytes: Int64 { max(0, totalBytes - freeBytes) }
    var usedFraction: Double {
        guard totalBytes > 0 else { return 0 }
        return Double(usedBytes) / Double(totalBytes)
    }
}

enum CleanupScanScope: String, CaseIterable, Identifiable, Sendable {
    case standardLocations
    case folder

    var id: String { rawValue }

    var title: String {
        switch self {
        case .standardLocations: "Standardorte"
        case .folder: "Ein Ordner"
        }
    }
}

enum CleanupScanActivity: Equatable, Sendable {
    case checking(CleanupCategory)
    case scanningFolder(Int)
    case finishing

    var title: String {
        switch self {
        case .checking(let category): "\(category.title) werden geprüft …"
        case .scanningFolder(let count): "\(count.formatted()) Dateien geprüft …"
        case .finishing: "Ergebnisse werden sortiert …"
        }
    }
}

enum CleanupCategory: String, CaseIterable, Identifiable, Sendable {
    case caches
    case logs
    case brokenDownloads
    case diskImages

    var id: String { rawValue }

    var title: String {
        switch self {
        case .caches: "Benutzer-Caches"
        case .logs: "Protokolle"
        case .brokenDownloads: "Abgebrochene Downloads"
        case .diskImages: "Alte DMG-Dateien"
        }
    }

    var detail: String {
        switch self {
        case .caches: "Neu erstellbare Daten aus deinem Benutzerordner"
        case .logs: "Alte Benutzerprotokolle und Absturzberichte"
        case .brokenDownloads: "Unvollständige Dateien älter als 24 Stunden"
        case .diskImages: "Nicht eingebundene Images älter als 30 Tage"
        }
    }

    var symbol: String {
        switch self {
        case .caches: "archivebox"
        case .logs: "doc.text"
        case .brokenDownloads: "arrow.down.circle"
        case .diskImages: "opticaldisc"
        }
    }
}

struct CleanableItem: Identifiable, Hashable, Sendable {
    let url: URL
    let category: CleanupCategory
    let sizeBytes: Int64
    let modifiedAt: Date

    var id: String { url.standardizedFileURL.path }
    var name: String { url.lastPathComponent }
}

struct CleanupReport: Equatable, Sendable {
    let items: [CleanableItem]
    let scannedAt: Date
    var wasTruncated = false
    var sourceFolder: URL?

    var totalBytes: Int64 { items.reduce(0) { $0 + $1.sizeBytes } }

    func bytes(for category: CleanupCategory) -> Int64 {
        items.filter { $0.category == category }.reduce(0) { $0 + $1.sizeBytes }
    }

    func count(for category: CleanupCategory) -> Int {
        items.count { $0.category == category }
    }
}

struct FileEntry: Identifiable, Hashable, Sendable {
    let url: URL
    let sizeBytes: Int64
    let modifiedAt: Date
    let accessedAt: Date?
    var isDirectory = false

    var id: String { url.standardizedFileURL.path }
    var name: String { url.lastPathComponent }
}

struct DuplicateGroup: Identifiable, Hashable, Sendable {
    let id: String
    let files: [FileEntry]

    var redundantBytes: Int64 {
        files.dropFirst().reduce(0) { $0 + $1.sizeBytes }
    }

    var suggestedFileIDs: Set<String> { Set(files.dropFirst().map(\.id)) }
}

struct CleanupTip: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let detail: String
    let symbol: String
}

enum Format {
    static func bytes(_ value: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useBytes, .useKB, .useMB, .useGB, .useTB]
        formatter.countStyle = .file
        formatter.includesUnit = true
        formatter.isAdaptive = true
        return formatter.string(fromByteCount: max(0, value))
    }

    static func count(_ value: Int, singular: String, plural: String? = nil) -> String {
        "\(value) \(value == 1 ? singular : (plural ?? singular))"
    }

    static func date(_ value: Date) -> String {
        value.formatted(date: .abbreviated, time: .omitted)
    }
}
