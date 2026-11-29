import SwiftUI

struct MaintenanceAction: Identifiable {
    let id: String
    let title: String
    let detail: String
    let symbol: String
    let executable: String
    let arguments: [String]

    static let all = [
        MaintenanceAction(
            id: "periodic",
            title: "macOS-Wartungsskripte",
            detail: "Führt die mit macOS gelieferten täglichen, wöchentlichen und monatlichen periodic-Skripte aus.",
            symbol: "wrench.and.screwdriver",
            executable: "/usr/sbin/periodic",
            arguments: ["daily", "weekly", "monthly"]
        ),
        MaintenanceAction(
            id: "dns",
            title: "DNS-Antwortcache leeren",
            detail: "Leert den lokalen DNS-Cache und startet mDNSResponder kontrolliert neu. Verbindungen können kurz ausfallen.",
            symbol: "network",
            executable: "/bin/sh",
            arguments: ["-c", "/usr/bin/dscacheutil -flushcache; /usr/bin/killall -HUP mDNSResponder"]
        )
    ]
}

@MainActor
final class MaintenanceViewModel: ObservableObject {
    @Published private(set) var runningID: String?
    @Published var messages: [String: String] = [:]

    func run(_ action: MaintenanceAction) {
        guard runningID == nil else { return }
        runningID = action.id
        Task {
            let result = await ProcessRunner.runAsAdministrator(action.executable, action.arguments)
            messages[action.id] = result.succeeded
                ? "Erfolgreich abgeschlossen."
                : (result.output.isEmpty ? "Nicht ausgeführt. Die Administratorfreigabe wurde möglicherweise abgebrochen." : result.output)
            runningID = nil
        }
    }
}

struct MaintenanceView: View {
    @StateObject private var model = MaintenanceViewModel()

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                PageHeader(title: "Wartung", subtitle: "Nur dokumentierte, mit macOS gelieferte Werkzeuge. Administratorrechte fragt das System direkt bei dir an.", symbol: "wrench.and.screwdriver")
                ForEach(MaintenanceAction.all) { action in
                    Card {
                        HStack(alignment: .top, spacing: 18) {
                            Image(systemName: action.symbol).font(Typo.title2).foregroundStyle(Theme.accent).frame(width: 44)
                            VStack(alignment: .leading, spacing: 8) {
                                Text(action.title).font(Typo.title3).foregroundStyle(Theme.ink)
                                Text(action.detail).font(Typo.subheadline).foregroundStyle(Theme.secondaryInk).fixedSize(horizontal: false, vertical: true)
                                if let message = model.messages[action.id] {
                                    Text(message).font(Typo.caption).foregroundStyle(Theme.secondaryInk).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
                                }
                            }
                            Spacer()
                            if model.runningID == action.id { ProgressView().controlSize(.small) }
                            Button("Ausführen") { model.run(action) }.buttonStyle(SecondaryButtonStyle()).disabled(model.runningID != nil)
                        }
                    }
                }
                InlineMessage(text: "Sift verwendet keine versteckten Hintergrund-Daemons und umgeht keine macOS-Rechte. Bei jedem administrativen Vorgang erscheint der Systemdialog.", symbol: "lock.shield")
            }.pagePadding()
        }.background(Theme.background)
    }
}
