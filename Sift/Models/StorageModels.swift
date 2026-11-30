import Foundation

enum StorageCategoryDestination: Equatable, Sendable {
    case applications
    case cleanup
    case largeFiles
    case finder
}

enum StorageCategory: String, CaseIterable, Identifiable, Sendable {
    case applications
    case documents
    case downloads
    case desktop
    case pictures
    case music
    case movies
    case appSupport
    case caches
    case logs
    case developer
    case systemAppSupport
    case systemCaches
    case systemLogs
    case systemDeveloper
    case temporaryData
    case trash

    var id: String { rawValue }

    var title: String {
        switch self {
        case .applications: "Programme"
        case .documents: "Dokumente"
        case .downloads: "Downloads"
        case .desktop: "Schreibtisch"
        case .pictures: "Bilder"
        case .music: "Musik"
        case .movies: "Filme"
        case .appSupport: "App-Daten"
        case .caches: "Caches"
        case .logs: "Protokolle"
        case .developer: "Entwicklerdaten"
        case .systemAppSupport: "System-App-Daten"
        case .systemCaches: "System-Caches"
        case .systemLogs: "System-Protokolle"
        case .systemDeveloper: "System-Entwicklerdaten"
        case .temporaryData: "Temporäre Daten"
        case .trash: "Papierkorb"
        }
    }

    var detail: String {
        switch self {
        case .applications: "Programme in /Applications und deinem Benutzerordner"
        case .documents: "Persönliche Dokumente"
        case .downloads: "Geladene Dateien und Installationspakete"
        case .desktop: "Dateien auf dem Schreibtisch"
        case .pictures: "Fotos, Bildarchive und Vorschaubilder"
        case .music: "Musik, Hörbücher und Musikbibliothek"
        case .movies: "Filme und Videoprojekte"
        case .appSupport: "Daten, die Programme im Benutzerordner ablegen"
        case .caches: "Neu erstellbare Programmdaten"
        case .logs: "Protokolle und Absturzberichte"
        case .developer: "Xcode, Simulatoren und Entwicklerwerkzeuge"
        case .systemAppSupport: "Von Programmen für alle Benutzer abgelegt"
        case .systemCaches: "Gemeinsame Caches unter /Library"
        case .systemLogs: "Gemeinsame Protokolle unter /Library"
        case .systemDeveloper: "Geteilte Xcode- und Simulator-Daten"
        case .temporaryData: "Kurzlebige Dateien, Caches und Installationsreste"
        case .trash: "Bereits gelöschte Objekte, bis der Papierkorb geleert wird"
        }
    }

    var symbol: String {
        switch self {
        case .applications: "square.stack.3d.up"
        case .documents: "doc.text"
        case .downloads: "arrow.down.circle"
        case .desktop: "desktopcomputer"
        case .pictures: "photo"
        case .music: "music.note"
        case .movies: "film"
        case .appSupport: "shippingbox"
        case .caches: "archivebox"
        case .logs: "doc.text.magnifyingglass"
        case .developer: "hammer"
        case .systemAppSupport: "building.2"
        case .systemCaches: "archivebox"
        case .systemLogs: "doc.text"
        case .systemDeveloper: "hammer"
        case .temporaryData: "clock.arrow.circlepath"
        case .trash: "trash"
        }
    }

    var destination: StorageCategoryDestination {
        switch self {
        case .applications: .applications
        case .caches, .logs, .systemCaches, .systemLogs: .cleanup
        case .trash: .finder
        case .documents, .downloads, .desktop, .pictures, .music, .movies, .appSupport, .developer, .systemAppSupport, .systemDeveloper, .temporaryData: .largeFiles
        }
    }

    func urls(home: URL) -> [URL] {
        switch self {
        case .applications:
            return [
                URL(fileURLWithPath: "/Applications"),
                home.appendingPathComponent("Applications")
            ]
        case .documents: return [home.appendingPathComponent("Documents")]
        case .downloads: return [home.appendingPathComponent("Downloads")]
        case .desktop: return [home.appendingPathComponent("Desktop")]
        case .pictures: return [home.appendingPathComponent("Pictures")]
        case .music: return [home.appendingPathComponent("Music")]
        case .movies: return [home.appendingPathComponent("Movies")]
        case .appSupport: return [home.appendingPathComponent("Library/Application Support")]
        case .caches: return [home.appendingPathComponent("Library/Caches")]
        case .logs: return [home.appendingPathComponent("Library/Logs")]
        case .developer: return [home.appendingPathComponent("Library/Developer")]
        case .systemAppSupport: return [URL(fileURLWithPath: "/Library/Application Support")]
        case .systemCaches: return [URL(fileURLWithPath: "/Library/Caches")]
        case .systemLogs: return [URL(fileURLWithPath: "/Library/Logs")]
        case .systemDeveloper: return [URL(fileURLWithPath: "/Library/Developer")]
        case .temporaryData: return [FileManager.default.temporaryDirectory.deletingLastPathComponent()]
        case .trash: return [home.appendingPathComponent(".Trash")]
        }
    }

    func primaryURL(home: URL) -> URL? {
        urls(home: home).first { FileManager.default.fileExists(atPath: $0.path) }
    }
}

struct StorageMeasurement: Identifiable, Equatable, Sendable {
    let category: StorageCategory
    let bytes: Int64
    let isReadable: Bool

    var id: String { category.id }
}

struct StorageExtraItem: Identifiable, Equatable, Sendable {
    let url: URL
    let bytes: Int64
    let isDirectory: Bool

    var id: String { url.path }
    var name: String { url.lastPathComponent }
}

struct StorageAnalysisProgress: Equatable, Sendable {
    let title: String
    let index: Int
    let total: Int
}

struct StorageOverviewReport: Equatable, Sendable {
    let measurements: [StorageMeasurement]
    let totalBytes: Int64
    let usedBytes: Int64
    let freeBytes: Int64
    let scannedAt: Date
    var extras: [StorageExtraItem] = []

    var accountedMeasurements: [StorageMeasurement] {
        measurements.filter { $0.category != .temporaryData }
    }
    var categoryBytes: Int64 { accountedMeasurements.reduce(0) { $0 + $1.bytes } }
    var extrasBytes: Int64 { extras.reduce(0) { $0 + $1.bytes } }
    var measuredBytes: Int64 { categoryBytes + extrasBytes }
    var temporaryMeasurement: StorageMeasurement? {
        measurements.first { $0.category == .temporaryData }
    }
    var residualBytes: Int64 { max(0, usedBytes - measuredBytes) }
    var overlapBytes: Int64 { max(0, measuredBytes - usedBytes) }
    var scaleBytes: Int64 { max(1, max(usedBytes, measuredBytes)) }
    var usedFraction: Double {
        guard totalBytes > 0 else { return 0 }
        return Double(usedBytes) / Double(totalBytes)
    }

    func measurement(for category: StorageCategory) -> StorageMeasurement? {
        measurements.first { $0.category == category }
    }
}
