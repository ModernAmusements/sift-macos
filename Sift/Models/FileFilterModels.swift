import Foundation
import UniformTypeIdentifiers

enum FileTypeCategory: String, CaseIterable, Identifiable, Sendable {
    case documents
    case images
    case video
    case audio
    case archives
    case code
    case other

    var id: String { rawValue }

    var title: String {
        switch self {
        case .documents: "Dokumente"
        case .images: "Bilder"
        case .video: "Videos"
        case .audio: "Audio"
        case .archives: "Archive"
        case .code: "Code"
        case .other: "Andere"
        }
    }

    var symbol: String {
        switch self {
        case .documents: "doc.text"
        case .images: "photo"
        case .video: "film"
        case .audio: "waveform"
        case .archives: "archivebox"
        case .code: "chevron.left.forwardslash.chevron.right"
        case .other: "square.grid.2x2"
        }
    }

    private static let codeExtensions: Set<String> = [
        "swift", "m", "mm", "h", "hpp", "c", "cc", "cpp", "cs", "java", "kt", "kts",
        "js", "jsx", "ts", "tsx", "py", "rb", "go", "rs", "php", "sh", "zsh", "bash",
        "html", "htm", "css", "scss", "sass", "less", "json", "yaml", "yml", "toml",
        "xml", "plist", "sql", "graphql", "proto"
    ]

    private static let imageExtensions: Set<String> = [
        "jpg", "jpeg", "png", "heic", "heif", "gif", "tif", "tiff", "bmp", "webp",
        "svg", "raw", "dng", "cr2", "nef", "arw"
    ]

    private static let videoExtensions: Set<String> = [
        "mp4", "mov", "m4v", "avi", "mkv", "webm", "mpg", "mpeg", "wmv", "flv"
    ]

    private static let audioExtensions: Set<String> = [
        "mp3", "m4a", "wav", "aiff", "flac", "ogg", "opus", "aac", "wma"
    ]

    private static let archiveExtensions: Set<String> = [
        "zip", "rar", "7z", "tar", "gz", "bz2", "xz", "tgz", "tbz2", "zst"
    ]

    private static let documentExtensions: Set<String> = [
        "pdf", "doc", "docx", "xls", "xlsx", "ppt", "pptx", "key", "pages", "numbers",
        "odt", "ods", "odp", "rtf", "txt", "md", "markdown", "csv", "epub"
    ]

    static func category(for url: URL) -> FileTypeCategory {
        let ext = url.pathExtension.lowercased()
        guard !ext.isEmpty else { return .other }
        if codeExtensions.contains(ext) { return .code }
        if imageExtensions.contains(ext) { return .images }
        if videoExtensions.contains(ext) { return .video }
        if audioExtensions.contains(ext) { return .audio }
        if archiveExtensions.contains(ext) { return .archives }
        if documentExtensions.contains(ext) { return .documents }

        guard let type = UTType(filenameExtension: ext) else { return .other }
        if type.conforms(to: .image) { return .images }
        if type.conforms(to: .movie) || type.conforms(to: .video) { return .video }
        if type.conforms(to: .audio) { return .audio }
        if type.conforms(to: .archive) { return .archives }
        if type.conforms(to: .sourceCode) { return .code }
        if type.conforms(to: .text) || type.conforms(to: .pdf) || type.conforms(to: .rtf)
            || type.conforms(to: .spreadsheet) || type.conforms(to: .presentation) {
            return .documents
        }
        return .other
    }
}

enum FileSizeFilter: String, CaseIterable, Identifiable, Sendable {
    case all
    case small
    case medium
    case large

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: "Alle Größen"
        case .small: "Klein (< 10 MB)"
        case .medium: "Mittel (10–100 MB)"
        case .large: "Groß (≥ 100 MB)"
        }
    }

    func matches(_ bytes: Int64) -> Bool {
        switch self {
        case .all: true
        case .small: bytes < 10_000_000
        case .medium: bytes >= 10_000_000 && bytes < 100_000_000
        case .large: bytes >= 100_000_000
        }
    }
}

enum FileAgeFilter: String, CaseIterable, Identifiable, Sendable {
    case all
    case days30
    case year1
    case years3
    case years5

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: "Jedes Alter"
        case .days30: "Älter als 30 Tage"
        case .year1: "Älter als 1 Jahr"
        case .years3: "Älter als 3 Jahre"
        case .years5: "Älter als 5 Jahre"
        }
    }

    var interval: TimeInterval? {
        switch self {
        case .all: nil
        case .days30: 30 * 24 * 60 * 60
        case .year1: 365 * 24 * 60 * 60
        case .years3: 3 * 365 * 24 * 60 * 60
        case .years5: 5 * 365 * 24 * 60 * 60
        }
    }

    func matches(_ date: Date, now: Date) -> Bool {
        guard let interval else { return true }
        return now.timeIntervalSince(date) >= interval
    }
}

struct FileResultFilter: Sendable {
    var types: Set<FileTypeCategory> = Set(FileTypeCategory.allCases)
    var searchText: String = ""
    var size: FileSizeFilter = .all
    var age: FileAgeFilter = .all
    var folder: String? = nil

    func apply(
        to files: [FileEntry],
        typesByID: [String: FileTypeCategory] = [:],
        foldersByID: [String: String] = [:],
        now: Date = Date()
    ) -> [FileEntry] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        return files.filter { file in
            if let folder, foldersByID[file.id] != folder { return false }
            let type = typesByID[file.id] ?? FileTypeCategory.category(for: file.url)
            guard types.contains(type) else { return false }
            guard query.isEmpty || file.name.localizedCaseInsensitiveContains(query) else { return false }
            guard size.matches(file.sizeBytes) else { return false }
            let lastUsed = file.accessedAt ?? file.modifiedAt
            return age.matches(lastUsed, now: now)
        }
    }
}

enum FileFolderName {
    static func topLevel(for file: FileEntry, root: URL) -> String {
        let rootPath = root.standardizedFileURL.path
        let filePath = file.url.standardizedFileURL.path
        let prefix = rootPath.hasSuffix("/") ? rootPath : rootPath + "/"
        guard filePath.hasPrefix(prefix) else {
            return file.url.deletingLastPathComponent().lastPathComponent
        }
        let relative = String(filePath.dropFirst(prefix.count))
        let parts = relative.split(separator: "/", omittingEmptySubsequences: true)
        guard parts.count > 1 else { return "Direkt im Ordner" }
        return String(parts[0])
    }
}
