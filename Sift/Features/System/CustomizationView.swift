import SwiftUI

struct CustomizationOption: Identifiable {
    let id: String
    let title: String
    let detail: String
    let domain: String
    let key: String
    let processToRestart: String?

    static let all = [
        CustomizationOption(id: "extensions", title: "Alle Dateiendungen zeigen", detail: "Finder zeigt Erweiterungen wie .pdf und .jpg immer an.", domain: "NSGlobalDomain", key: "AppleShowAllExtensions", processToRestart: "Finder"),
        CustomizationOption(id: "hidden", title: "Ausgeblendete Dateien zeigen", detail: "Finder blendet versteckte Benutzerdateien ein. Systemrechte ändern sich nicht.", domain: "com.apple.finder", key: "AppleShowAllFiles", processToRestart: "Finder"),
        CustomizationOption(id: "path", title: "Finder-Pfadleiste zeigen", detail: "Zeigt den vollständigen Ort am unteren Fensterrand.", domain: "com.apple.finder", key: "ShowPathbar", processToRestart: "Finder"),
        CustomizationOption(id: "status", title: "Finder-Statusleiste zeigen", detail: "Zeigt Objektanzahl und freien Speicher im Finder.", domain: "com.apple.finder", key: "ShowStatusBar", processToRestart: "Finder"),
        CustomizationOption(id: "dock", title: "Dock automatisch ausblenden", detail: "Das Dock erscheint nur, wenn der Zeiger den Bildschirmrand berührt.", domain: "com.apple.dock", key: "autohide", processToRestart: "Dock")
    ]
}

@MainActor
final class CustomizationViewModel: ObservableObject {
    @Published var values: [String: Bool] = [:]
    @Published private(set) var isLoading = false
    @Published var message: String?

    func load() {
        guard !isLoading else { return }
        isLoading = true
        Task {
            for option in CustomizationOption.all {
                let result = await ProcessRunner.run("/usr/bin/defaults", ["read", option.domain, option.key])
                values[option.id] = result.succeeded && ["1", "true", "yes"].contains(result.output.lowercased())
            }
            isLoading = false
        }
    }

    func apply(_ option: CustomizationOption, enabled: Bool) async {
        let write = await ProcessRunner.run("/usr/bin/defaults", ["write", option.domain, option.key, "-bool", enabled ? "true" : "false"])
        guard write.succeeded else {
            message = write.output.isEmpty ? "Die Einstellung konnte nicht geschrieben werden." : write.output
            return
        }
        if let process = option.processToRestart {
            _ = await ProcessRunner.run("/usr/bin/killall", [process])
        }
        values[option.id] = enabled
        message = "\(option.title) wurde \(enabled ? "aktiviert" : "deaktiviert")."
    }
}

struct CustomizationView: View {
    @StateObject private var model = CustomizationViewModel()
    @State private var pending: (option: CustomizationOption, enabled: Bool)?

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                PageHeader(title: "macOS anpassen", subtitle: "Dokumentierte Finder- und Dock-Einstellungen mit sofortigem Rückweg. Keine Optimierungen an Schutzfunktionen.", symbol: "slider.horizontal.3")
                Card(padding: 0) {
                    ForEach(CustomizationOption.all) { option in
                        HStack(spacing: 16) {
                            VStack(alignment: .leading, spacing: 5) {
                                Text(option.title).font(Typo.headline).foregroundStyle(Theme.ink)
                                Text(option.detail).font(Typo.caption).foregroundStyle(Theme.secondaryInk)
                            }
                            Spacer()
                            Toggle("", isOn: Binding(get: { model.values[option.id] ?? false }, set: { enabled in
                                pending = (option, enabled)
                            })).toggleStyle(.switch).labelsHidden().disabled(model.isLoading)
                        }.padding(20)
                        if option.id != CustomizationOption.all.last?.id { Divider().padding(.horizontal, 20) }
                    }
                }
                InlineMessage(text: "Beim Anwenden werden Finder oder Dock kurz neu gestartet. Geöffnete Finder-Fenster können sich schließen. Die Einstellungen lassen sich hier jederzeit zurücksetzen.")
                if let message = model.message { InlineMessage(text: message) }
            }.pagePadding()
        }.background(Theme.background)
        .task { model.load() }
        .alert("Einstellung anwenden?", isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } })) {
            Button("Abbrechen", role: .cancel) { pending = nil }
            Button("Anwenden") {
                guard let pending else { return }
                self.pending = nil
                Task { await model.apply(pending.option, enabled: pending.enabled) }
            }
        } message: {
            Text(pending.map { "\($0.option.title) \($0.enabled ? "aktivieren" : "deaktivieren") und \(pending?.option.processToRestart ?? "die App") neu starten." } ?? "")
        }
    }
}
