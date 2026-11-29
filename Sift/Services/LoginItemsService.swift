import Foundation

enum LoginDisabledParser {
    static func parse(_ output: String) -> [String: Bool] {
        var values: [String: Bool] = [:]
        for line in output.split(separator: "\n") {
            let parts = line.split(separator: "=>", maxSplits: 1).map(String.init)
            guard parts.count == 2 else { continue }
            let label = parts[0].trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: "\""))
            let state = parts[1].trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            values[label] = state.contains("disabled") || state == "true" || state == "1"
        }
        return values
    }
}

actor LoginItemsService {
    func items() async throws -> [LoginItem] {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let root = home.appendingPathComponent("Library/LaunchAgents")
        guard FileManager.default.fileExists(atPath: root.path) else { return [] }
        let disabledOutput = await ProcessRunner.run("/bin/launchctl", ["print-disabled", "gui/\(geteuid())"])
        let disabled = LoginDisabledParser.parse(disabledOutput.output)
        let urls = try FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil).filter { $0.pathExtension == "plist" }
        return urls.compactMap { url in
            guard let data = try? Data(contentsOf: url),
                  let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
                  let label = plist["Label"] as? String else { return nil }
            let arguments = plist["ProgramArguments"] as? [String]
            let program = (plist["Program"] as? String) ?? arguments?.first ?? "Nicht angegeben"
            let plistDisabled = plist["Disabled"] as? Bool ?? false
            return LoginItem(
                plistURL: url,
                label: label,
                program: program,
                runAtLoad: plist["RunAtLoad"] as? Bool ?? false,
                isEnabled: !(plistDisabled || disabled[label] == true)
            )
        }.sorted { $0.label.localizedCaseInsensitiveCompare($1.label) == .orderedAscending }
    }

    func setEnabled(_ enabled: Bool, for item: LoginItem) async -> CommandResult {
        await ProcessRunner.run("/bin/launchctl", [
            enabled ? "enable" : "disable",
            "gui/\(geteuid())/\(item.label)"
        ])
    }
}
