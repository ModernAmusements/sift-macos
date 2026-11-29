import Darwin
import Foundation

actor ProtectionScanner {
    func scan() async throws -> [ProtectionFinding] {
        var findings: [ProtectionFinding] = []
        try await scanLaunchAgents(into: &findings)
        try await scanDownloads(into: &findings)
        let unique = Dictionary(grouping: findings, by: \.id).compactMap { $0.value.first }
        return unique.sorted { $0.severity == $1.severity ? $0.url.path < $1.url.path : $0.severity == .warning }
    }

    private func scanLaunchAgents(into findings: inout [ProtectionFinding]) async throws {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let roots = [
            home.appendingPathComponent("Library/LaunchAgents"),
            URL(fileURLWithPath: "/Library/LaunchAgents")
        ]
        for root in roots where FileManager.default.fileExists(atPath: root.path) {
            let urls = try FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)
            for url in urls where url.pathExtension == "plist" {
                try Task.checkCancellation()
                guard let data = try? Data(contentsOf: url),
                      let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any] else { continue }
                let arguments = (plist["ProgramArguments"] as? [String]) ?? []
                let program = (plist["Program"] as? String) ?? arguments.first ?? ""
                let command = ([program] + arguments).joined(separator: " ").lowercased()
                let path = NSString(string: program).expandingTildeInPath
                let dangerousTemporaryLocation = path.hasPrefix("/tmp/") || path.hasPrefix("/private/tmp/") || path.hasPrefix("/var/folders/")
                if dangerousTemporaryLocation {
                    findings.append(ProtectionFinding(
                        url: url,
                        severity: .warning,
                        title: "Startobjekt in temporärem Speicher",
                        reason: "Das Programm wird aus einem flüchtigen Ordner gestartet. Prüfe Herkunft und Zweck dieses Startobjekts."
                    ))
                }
                let downloadsAtLogin = (command.contains("curl ") || command.contains("wget ")) && command.contains("http")
                if downloadsAtLogin {
                    findings.append(ProtectionFinding(
                        url: url,
                        severity: .review,
                        title: "Startobjekt mit Netzwerk-Download",
                        reason: "Das Startobjekt enthält curl oder wget mit einer Internetadresse. Das kann legitim sein, verdient aber eine Prüfung."
                    ))
                }
                if path.hasPrefix(home.appendingPathComponent("Downloads").path + "/") {
                    findings.append(ProtectionFinding(
                        url: url,
                        severity: .warning,
                        title: "Programmstart aus Downloads",
                        reason: "Ein dauerhaftes Startobjekt verweist auf ein Programm im Downloads-Ordner."
                    ))
                }
            }
        }
    }

    private func scanDownloads(into findings: inout [ProtectionFinding]) async throws {
        let downloads = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Downloads")
        guard FileManager.default.fileExists(atPath: downloads.path) else { return }
        let children = try FileManager.default.contentsOfDirectory(at: downloads, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])
        var assessed = 0
        for url in children where ["app", "pkg"].contains(url.pathExtension.lowercased()) {
            guard assessed < 40 else { break }
            assessed += 1
            try Task.checkCancellation()
            let type = url.pathExtension.lowercased() == "app" ? "execute" : "install"
            let result = await ProcessRunner.run("/usr/sbin/spctl", ["--assess", "--type", type, url.path])
            if !result.succeeded {
                findings.append(ProtectionFinding(
                    url: url,
                    severity: .review,
                    title: "Gatekeeper-Prüfung nicht bestanden",
                    reason: result.output.isEmpty ? "Gatekeeper akzeptiert dieses Objekt nicht. Öffne es nicht, bis die Herkunft geklärt ist." : result.output
                ))
            }
        }
    }
}

final class DirectoryMonitor: @unchecked Sendable {
    private var sources: [DispatchSourceFileSystemObject] = []
    private var descriptors: [Int32] = []

    func start(urls: [URL], handler: @escaping @Sendable () -> Void) {
        stop()
        for url in urls {
            let descriptor = open(url.path, O_EVTONLY)
            guard descriptor >= 0 else { continue }
            let source = DispatchSource.makeFileSystemObjectSource(
                fileDescriptor: descriptor,
                eventMask: [.write, .rename, .delete, .attrib],
                queue: .global(qos: .utility)
            )
            source.setEventHandler(handler: handler)
            source.setCancelHandler { close(descriptor) }
            descriptors.append(descriptor)
            sources.append(source)
            source.resume()
        }
    }

    func stop() {
        sources.forEach { $0.cancel() }
        sources = []
        descriptors = []
    }

    deinit { stop() }
}
