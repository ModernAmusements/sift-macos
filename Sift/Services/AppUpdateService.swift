import Foundation

actor AppUpdateService {
    private struct LookupResponse: Decodable {
        struct Result: Decodable {
            let version: String
            let trackViewUrl: URL?
        }
        let results: [Result]
    }

    func check(for apps: [InstalledApp]) async throws -> [AppUpdate] {
        let storeApps = apps.filter(\.hasAppStoreReceipt).prefix(50)
        var updates: [AppUpdate] = []
        let session = URLSession(configuration: .ephemeral)
        for app in storeApps {
            try Task.checkCancellation()
            var components = URLComponents(string: "https://itunes.apple.com/lookup")
            components?.queryItems = [
                URLQueryItem(name: "bundleId", value: app.bundleIdentifier),
                URLQueryItem(name: "country", value: "de"),
                URLQueryItem(name: "entity", value: "macSoftware")
            ]
            guard let url = components?.url else { continue }
            let (data, response) = try await session.data(from: url)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else { continue }
            let lookup = try JSONDecoder().decode(LookupResponse.self, from: data)
            guard let result = lookup.results.first,
                  VersionComparator.isNewer(result.version, than: app.version) else { continue }
            updates.append(AppUpdate(app: app, availableVersion: result.version, storeURL: result.trackViewUrl))
        }
        return updates
    }
}
