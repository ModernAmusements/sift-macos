import Foundation

actor TimeMachineService {
    func snapshots() async -> [TimeMachineSnapshot] {
        let result = await ProcessRunner.run("/usr/bin/tmutil", ["listlocalsnapshots", "/"])
        guard result.succeeded else { return [] }
        return result.output.split(separator: "\n").map(String.init).compactMap { line in
            let name = line.trimmingCharacters(in: .whitespacesAndNewlines)
            guard name.hasPrefix("com.apple.TimeMachine.") else { return nil }
            let datePart = name.replacingOccurrences(of: "com.apple.TimeMachine.", with: "").replacingOccurrences(of: ".local", with: "")
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.dateFormat = "yyyy-MM-dd-HHmmss"
            return TimeMachineSnapshot(name: name, date: formatter.date(from: datePart))
        }.sorted { ($0.date ?? .distantPast) > ($1.date ?? .distantPast) }
    }

    func thin(bytes: Int64) async -> CommandResult {
        await ProcessRunner.runAsAdministrator("/usr/bin/tmutil", ["thinlocalsnapshots", "/", String(bytes), "4"])
    }

    func delete(_ snapshot: TimeMachineSnapshot) async -> CommandResult {
        let name = snapshot.name.replacingOccurrences(of: "com.apple.TimeMachine.", with: "").replacingOccurrences(of: ".local", with: "")
        return await ProcessRunner.runAsAdministrator("/usr/bin/tmutil", ["deletelocalsnapshots", name])
    }
}
