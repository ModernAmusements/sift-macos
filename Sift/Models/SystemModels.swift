import Foundation

struct InstalledApp: Identifiable, Hashable, Sendable {
    let url: URL
    let name: String
    let bundleIdentifier: String
    let version: String
    let sizeBytes: Int64
    let hasAppStoreReceipt: Bool

    var id: String { url.standardizedFileURL.path }
    var canUninstall: Bool { !bundleIdentifier.hasPrefix("com.apple.") && !url.path.hasPrefix("/System/") }
}

struct RelatedAppFile: Identifiable, Hashable, Sendable {
    let url: URL
    let sizeBytes: Int64
    var id: String { url.path }
}

struct AppUpdate: Identifiable, Hashable, Sendable {
    let app: InstalledApp
    let availableVersion: String
    let storeURL: URL?
    var id: String { app.id }
}

struct AppMemory: Identifiable, Hashable {
    let processIdentifier: pid_t
    let name: String
    let bundleIdentifier: String?
    let bytes: UInt64

    var id: pid_t { processIdentifier }
}

struct MemorySnapshot: Equatable {
    let usedBytes: UInt64
    let availableBytes: UInt64
    let totalBytes: UInt64
}

struct LoginItem: Identifiable, Hashable, Sendable {
    let plistURL: URL
    let label: String
    let program: String
    let runAtLoad: Bool
    let isEnabled: Bool

    var id: String { plistURL.path }
}

enum FindingSeverity: String, Sendable {
    case warning
    case review
}

struct ProtectionFinding: Identifiable, Hashable, Sendable {
    let url: URL
    let severity: FindingSeverity
    let title: String
    let reason: String

    var id: String { url.path + reason }
}

struct TimeMachineSnapshot: Identifiable, Hashable, Sendable {
    let name: String
    let date: Date?

    var id: String { name }
}

struct DocumentVersionItem: Identifiable, Hashable, Sendable {
    let url: URL
    let versionCount: Int
    let sizeBytes: Int64
    var id: String { url.path }
}
