import AppKit
import SwiftUI

@MainActor
final class DocumentVersionsViewModel: ObservableObject {
    @Published var rootURL: URL?
    @Published private(set) var items: [DocumentVersionItem] = []
    @Published var selectedIDs: Set<String> = []
    @Published private(set) var hasScanned = false
    @Published private(set) var isBusy = false
    @Published private(set) var scanStartedAt: Date?
    @Published var message: String?
    private let service = DocumentVersionsService()

    func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.prompt = "Auswählen"
        if panel.runModal() == .OK {
            rootURL = panel.url
            items = []
            selectedIDs = []
            hasScanned = false
        }
    }

    func scan() {
        guard let rootURL else { return }
        isBusy = true
        scanStartedAt = Date()
        Task {
            do {
                items = try await service.scan(root: rootURL)
                hasScanned = true
                selectedIDs = []
            } catch {
                if !(error is CancellationError) { message = error.localizedDescription }
            }
            isBusy = false
            scanStartedAt = nil
        }
    }

    func selectAll() {
        selectedIDs = Set(items.map(\.id))
    }

    func clearSelection() {
        selectedIDs = []
    }

    func removeSelected() async {
        let urls = items.filter { selectedIDs.contains($0.id) }.map(\.url)
        guard !urls.isEmpty else { return }
        isBusy = true
        let result = await service.removeVersions(for: urls)
        message = "\(result.removed) alte Versionen entfernt."
        if !result.errors.isEmpty { message = result.errors.joined(separator: "\n") }
        if let rootURL, let refreshed = try? await service.scan(root: rootURL) {
            items = refreshed
        } else {
            items = []
        }
        selectedIDs = []
        isBusy = false
    }
}

struct DocumentVersionsView: View {
    @ObservedObject var model: DocumentVersionsViewModel
    @State private var confirm = false

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                PageHeader(title: "Dokumentversionen", subtitle: "Entferne gespeicherte Vorversionen ausgewählter Dateien. Das aktuelle Dokument bleibt unverändert.", symbol: "clock.arrow.circlepath")
                Card {
                    HStack(spacing: 12) {
                        Button(model.rootURL == nil ? "Ordner auswählen" : "Ordner ändern", action: model.chooseFolder)
                            .buttonStyle(SecondaryButtonStyle())
                            .disabled(model.isBusy)
                        if let root = model.rootURL {
                            Text(root.path)
                                .font(Typo.caption)
                                .foregroundStyle(Theme.secondaryInk)
                                .lineLimit(1)
                                .truncationMode(.middle)
                                .layoutPriority(1)
                        } else {
                            Text("Wähle einen Dokumentenordner.")
                                .font(Typo.caption)
                                .foregroundStyle(Theme.tertiaryInk)
                        }
                        Spacer(minLength: 8)
                        Button("Versionen suchen", action: model.scan)
                            .buttonStyle(PrimaryButtonStyle())
                            .disabled(model.rootURL == nil || model.isBusy)
                    }
                }
                if model.isBusy, model.scanStartedAt != nil {
                    ScanActivityBanner(
                        title: "Dokumentversionen werden gelesen …",
                        detail: model.rootURL.map { "Ordner: \($0.lastPathComponent)" },
                        startedAt: model.scanStartedAt
                    )
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
                if model.hasScanned {
                    if model.items.isEmpty {
                        Card { EmptyState(symbol: "checkmark.circle", title: "Keine alten Versionen", message: "Für Dateien in diesem Ordner meldet macOS keine entfernbaren Vorversionen.") }
                    } else {
                        HStack(spacing: 10) {
                            SectionHeader(title: "Dokumente", detail: "\(model.items.count)")
                            Spacer(minLength: 12)
                            Button("Alle auswählen", action: model.selectAll)
                                .disabled(model.items.isEmpty || model.isBusy)
                            Button("Auswahl aufheben", action: model.clearSelection)
                                .disabled(model.selectedIDs.isEmpty || model.isBusy)
                            Button("Ausgewählte Versionen entfernen") { confirm = true }
                                .buttonStyle(PrimaryButtonStyle())
                                .disabled(model.selectedIDs.isEmpty || model.isBusy)
                        }
                        .font(Typo.caption)
                        Card(padding: 0) {
                            ForEach(model.items) { item in
                                HStack(spacing: 14) {
                                    Toggle("", isOn: Binding(get: { model.selectedIDs.contains(item.id) }, set: { selected in
                                        if selected { model.selectedIDs.insert(item.id) } else { model.selectedIDs.remove(item.id) }
                                    }))
                                    .toggleStyle(.checkbox)
                                    .labelsHidden()
                                    .accessibilityLabel("\(item.url.lastPathComponent) auswählen")
                                    Image(systemName: "doc.on.doc").foregroundStyle(Theme.accent)
                                    VStack(alignment: .leading) {
                                        Text(item.url.lastPathComponent).foregroundStyle(Theme.ink)
                                        Text(item.url.deletingLastPathComponent().path).font(Typo.caption2).foregroundStyle(Theme.tertiaryInk).lineLimit(1).truncationMode(.middle)
                                    }
                                    Spacer()
                                    Text("\(item.versionCount) Versionen").font(Typo.footnote)
                                    Text(item.sizeBytes > 0 ? Format.bytes(item.sizeBytes) : "Größe nicht verfügbar").font(Typo.caption).foregroundStyle(Theme.secondaryInk)
                                }.padding(16)
                                if item.id != model.items.last?.id { Divider().padding(.leading, 48) }
                            }
                        }
                    }
                } else {
                    Card { EmptyState(symbol: "doc.text.magnifyingglass", title: "Versionen gezielt prüfen", message: "Wähle einen Dokumentenordner. Sift liest die Versionsinformationen über die native NSFileVersion-API.") }
                }
                InlineMessage(text: "Dieser Vorgang kann nicht über den Papierkorb rückgängig gemacht werden. Das aktuelle Dokument wird nicht gelöscht.", symbol: "exclamationmark.triangle")
                if let message = model.message { InlineMessage(text: message) }
            }.pagePadding()
        }.background(Theme.background)
        .alert("Alte Versionen endgültig entfernen?", isPresented: $confirm) {
            Button("Abbrechen", role: .cancel) {}
            Button("Versionen entfernen", role: .destructive) { Task { await model.removeSelected() } }
        } message: { Text("Die aktuellen Dokumente bleiben erhalten. Frühere Versionen können nicht wiederhergestellt werden.") }
    }
}
