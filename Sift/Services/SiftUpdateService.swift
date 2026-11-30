import Foundation

enum AppVersion {
    static var current: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.0.0"
    }

    static var build: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "0"
    }
}

struct SiftRelease: Identifiable, Hashable, Sendable {
    let tag: String
    let version: String
    let name: String?
    let pageURL: URL
    let publishedAt: Date?
    let isPrerelease: Bool

    var id: String { tag }
}

enum SiftUpdateCheck: Equatable, Sendable {
    case upToDate(current: String, latest: String)
    case available(current: String, release: SiftRelease)
}

enum SiftUpdateError: LocalizedError, Equatable {
    case invalidResponse
    case noPublishedRelease
    case httpStatus(Int)

    var errorDescription: String? {
        switch self {
        case .invalidResponse:
            "GitHub hat keine gültige Antwort geliefert."
        case .noPublishedRelease:
            "GitHub meldet keine veröffentlichte Sift-Version."
        case .httpStatus(let code):
            "GitHub hat die Anfrage abgelehnt (HTTP \(code))."
        }
    }
}

enum SiftReleaseParser {
    private struct Payload: Decodable {
        let tagName: String
        let name: String?
        let htmlURL: URL
        let publishedAt: Date?
        let prerelease: Bool
        let draft: Bool

        enum CodingKeys: String, CodingKey {
            case tagName = "tag_name"
            case name
            case htmlURL = "html_url"
            case publishedAt = "published_at"
            case prerelease
            case draft
        }
    }

    static func latest(from data: Data) throws -> SiftRelease? {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let payloads = try decoder.decode([Payload].self, from: data)

        return payloads
            .filter { !$0.draft }
            .map { payload in
                SiftRelease(
                    tag: payload.tagName,
                    version: normalizedVersion(from: payload.tagName),
                    name: payload.name,
                    pageURL: payload.htmlURL,
                    publishedAt: payload.publishedAt,
                    isPrerelease: payload.prerelease
                )
            }
            .max { lhs, rhs in
                if VersionComparator.isNewer(lhs.version, than: rhs.version) { return false }
                if VersionComparator.isNewer(rhs.version, than: lhs.version) { return true }
                return (lhs.publishedAt ?? .distantPast) < (rhs.publishedAt ?? .distantPast)
            }
    }

    static func normalizedVersion(from tag: String) -> String {
        let trimmed = tag.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalized = trimmed.drop(while: { !$0.isNumber })
        return normalized.isEmpty ? trimmed : String(normalized)
    }
}

actor SiftUpdateService {
    typealias Loader = @Sendable (URLRequest) async throws -> (Data, URLResponse)

    private static let releasesURL = URL(
        string: "https://api.github.com/repos/ModernAmusements/sift-macos/releases?per_page=20"
    )!

    private let load: Loader

    init(load: @escaping Loader = { request in
        try await SiftUpdateService.liveLoad(request)
    }) {
        self.load = load
    }

    func check(currentVersion: String) async throws -> SiftUpdateCheck {
        try Task.checkCancellation()
        var request = URLRequest(url: Self.releasesURL)
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.timeoutInterval = 15
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("2022-11-28", forHTTPHeaderField: "X-GitHub-Api-Version")
        request.setValue("Sift-macOS", forHTTPHeaderField: "User-Agent")

        let (data, response) = try await load(request)
        try Task.checkCancellation()
        guard let http = response as? HTTPURLResponse else {
            throw SiftUpdateError.invalidResponse
        }
        guard (200..<300).contains(http.statusCode) else {
            throw SiftUpdateError.httpStatus(http.statusCode)
        }
        guard let release = try SiftReleaseParser.latest(from: data) else {
            throw SiftUpdateError.noPublishedRelease
        }

        if VersionComparator.isNewer(release.version, than: currentVersion) {
            return .available(current: currentVersion, release: release)
        }
        return .upToDate(current: currentVersion, latest: release.version)
    }

    static func liveLoad(_ request: URLRequest) async throws -> (Data, URLResponse) {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 15
        configuration.timeoutIntervalForResource = 30
        let session = URLSession(configuration: configuration)
        defer { session.finishTasksAndInvalidate() }
        return try await session.data(for: request)
    }
}
