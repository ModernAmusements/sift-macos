import SwiftUI

@MainActor
final class LoginItemsViewModel: ObservableObject {
    @Published private(set) var items: [LoginItem] = []
    @Published private(set) var isLoading = false
    @Published var message: String?
    private let service = LoginItemsService()

    func load() {
        guard !isLoading else { return }
        isLoading = true
        Task {
            do { items = try await service.items() }
            catch { message = error.localizedDescription }
            isLoading = false
        }
    }

    func toggle(_ item: LoginItem) {
        let enabled = !item.isEnabled
        Task {
            let result = await service.setEnabled(enabled, for: item)
            if result.succeeded {
                if let index = items.firstIndex(of: item) {
                    items[index] = LoginItem(plistURL: item.plistURL, label: item.label, program: item.program, runAtLoad: item.runAtLoad, isEnabled: enabled)
                }
                message = "\(item.label) wird bei der nächsten Anmeldung \(enabled ? "aktiviert" : "deaktiviert"). Der laufende Prozess wurde nicht beendet."
            } else {
                message = result.output.isEmpty ? "launchctl konnte die Einstellung nicht ändern." : result.output
            }
        }
    }
}

struct LoginItemsView: View {
    @StateObject private var model = LoginItemsViewModel()

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                PageHeader(title: "Anmeldeobjekte", subtitle: "Verwalte Benutzer-LaunchAgents über launchctl. System-Daemons und Apple-Objekte werden nicht verändert.", symbol: "person.crop.circle.badge.checkmark")
                HStack {
                    SectionHeader(title: "Benutzer-LaunchAgents", detail: "\(model.items.count)")
                    Spacer()
                    Button("Neu laden", action: model.load).disabled(model.isLoading)
                    if model.isLoading { ProgressView().controlSize(.small) }
                }
                if model.items.isEmpty && !model.isLoading {
                    Card { EmptyState(symbol: "checkmark.circle", title: "Keine Benutzer-LaunchAgents", message: "Im Ordner ~/Library/LaunchAgents wurden keine lesbaren Objekte gefunden.") }
                } else {
                    Card(padding: 0) {
                        ForEach(model.items) { item in
                            HStack(spacing: 14) {
                                Image(systemName: item.isEnabled ? "checkmark.circle.fill" : "pause.circle")
                                    .font(Typo.title3).foregroundStyle(item.isEnabled ? Theme.accent : Theme.tertiaryInk)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(item.label).foregroundStyle(Theme.ink)
                                    Text(item.program).font(Typo.caption2).foregroundStyle(Theme.tertiaryInk).lineLimit(1).truncationMode(.middle)
                                    Text(item.runAtLoad ? "Startet bei Anmeldung" : "Startet bei Bedarf").font(Typo.caption2).foregroundStyle(Theme.secondaryInk)
                                }
                                Spacer()
                                Button(item.isEnabled ? "Deaktivieren" : "Aktivieren") { model.toggle(item) }
                                    .buttonStyle(SecondaryButtonStyle())
                            }.padding(16)
                            if item.id != model.items.last?.id { Divider().padding(.leading, 54) }
                        }
                    }
                }
                InlineMessage(text: "Die Änderung betrifft künftige Anmeldungen. Bereits laufende Prozesse werden nicht beendet. Prüfe unbekannte Objekte im Schutz-Bereich.")
                if let message = model.message { InlineMessage(text: message) }
            }.pagePadding()
        }.background(Theme.background)
        .task { if model.items.isEmpty { model.load() } }
    }
}
