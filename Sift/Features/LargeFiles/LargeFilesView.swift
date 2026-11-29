import AppKit
import SwiftUI

@MainActor
final class LargeFilesViewModel: ObservableObject {
    @Published var rootURL: URL?
    @Published var minimumMegabytes = 100.0
    @Published var unusedYears = 2.0
    @Published private(set) var files: [FileEntry] = []
    @Published var selectedIDs: Set<String> = []
    @Published private(set) var hasScanned = false
    @Published private(set) var isScanning = false
    @Published var message: String?

    private let scanner = LargeFileScanner()
    private let trash = TrashService()
    private var task: Task<Void, Never>?

    var selectedBytes: Int64 { files.filter { selectedIDs.contains($0.id) }.reduce(0) { $0 + $1.sizeBytes } }

    func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.prompt = "Auswählen"
        panel.directoryURL = rootURL ?? FileManager.default.homeDirectoryForCurrentUser
        if panel.runModal() == .OK {
            rootURL = panel.url
            files = []
            hasScanned = false
            selectedIDs = []
        }
    }

    func scan() {
        guard let rootURL, !isScanning else { return }
        isScanning = true
        message = nil
        var criteria = LargeFileCriteria()
        criteria.minimumBytes = Int64(minimumMegabytes * 1_000_000)
        criteria.unusedInterval = unusedYears * 365 * 24 * 60 * 60
        task = Task {
            do {
                let result = try await scanner.scan(root: rootURL, criteria: criteria)
                guard !Task.isCancelled else { return }
                files = result
                hasScanned = true
                selectedIDs = []
            } catch {
                if !(error is CancellationError) { message = error.localizedDescription }
            }
            isScanning = false
        }
    }

    func cancel() {
        task?.cancel()
        isScanning = false
    }

    func trashSelected() async {
        let selected = files.filter { selectedIDs.contains($0.id) }
        let result = await trash.trash(selected.map { ($0.url, $0.sizeBytes) })
        let paths = Set(result.movedURLs.map(\.path))
        files.removeAll { paths.contains($0.id) }
        selectedIDs.subtract(paths)
        message = "\(Format.bytes(result.movedBytes)) in den Papierkorb bewegt."
        if !result.errors.isEmpty { message = result.errors.joined(separator: "\n") }
    }
}

struct LargeFilesView: View {
    @StateObject private var model = LargeFilesViewModel()
    @State private var confirm = false

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                PageHeader(title: "Groß & alt", subtitle: "Finde große Dateien und Dokumente, die seit Jahren nicht geöffnet wurden. Keine Datei ist vorausgewählt.", symbol: "externaldrive")

                Card {
                    VStack(spacing: 18) {
                        HStack {
                            Button(model.rootURL == nil ? "Ordner auswählen" : "Ordner ändern", action: model.chooseFolder)
                                .buttonStyle(SecondaryButtonStyle())
                            if let root = model.rootURL {
                                Text(root.path).font(Typo.caption).foregroundStyle(Theme.secondaryInk).lineLimit(1).truncationMode(.middle)
                            }
                            Spacer()
                        }
                        HStack(spacing: 24) {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Groß ab \(Int(model.minimumMegabytes)) MB").font(Typo.footnote)
                                Slider(value: $model.minimumMegabytes, in: 25...2_000, step: 25).frame(width: 210)
                            }
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Ungenutzt seit \(Int(model.unusedYears)) Jahren").font(Typo.footnote)
                                Slider(value: $model.unusedYears, in: 1...10, step: 1).frame(width: 210)
                            }
                            Spacer()
                            Button("Durchsuchen", action: model.scan).buttonStyle(PrimaryButtonStyle()).disabled(model.rootURL == nil || model.isScanning)
                            if model.isScanning { Button("Abbrechen", action: model.cancel) }
                        }
                        if model.isScanning {
                            HStack { ProgressView().controlSize(.small); Text("Dateigrößen und Zugriffsdaten werden gelesen …").font(Typo.caption).foregroundStyle(Theme.secondaryInk) }
                        }
                    }
                }

                if model.hasScanned {
                    HStack {
                        SectionHeader(title: "Ergebnisse", detail: "\(model.files.count) Dateien")
                        Spacer()
                        Button("Auswahl aufheben") { model.selectedIDs = [] }.disabled(model.selectedIDs.isEmpty)
                        Button("In den Papierkorb") { confirm = true }.buttonStyle(PrimaryButtonStyle()).disabled(model.selectedIDs.isEmpty)
                    }
                    if model.files.isEmpty {
                        Card { EmptyState(symbol: "checkmark.circle", title: "Keine Treffer", message: "Mit diesen Grenzwerten gibt es hier nichts anzuzeigen.") }
                    } else {
                        Card(padding: 0) {
                            LazyVStack(spacing: 0) {
                                ForEach(model.files) { file in
                                    HStack(spacing: 14) {
                                        Toggle("", isOn: binding(for: file)).toggleStyle(.checkbox).labelsHidden()
                                        Image(systemName: "doc").foregroundStyle(Theme.accent).frame(width: 26)
                                        VStack(alignment: .leading, spacing: 3) {
                                            Text(file.name).foregroundStyle(Theme.ink).lineLimit(1)
                                            Text(file.url.deletingLastPathComponent().path).font(Typo.caption2).foregroundStyle(Theme.tertiaryInk).lineLimit(1).truncationMode(.middle)
                                            if let accessed = file.accessedAt {
                                                Text("Zuletzt geöffnet: \(Format.date(accessed))").font(Typo.caption2).foregroundStyle(Theme.secondaryInk)
                                            }
                                        }
                                        Spacer()
                                        Text(Format.bytes(file.sizeBytes)).font(Typo.headline).monospacedDigit()
                                    }
                                    .padding(16)
                                    if file.id != model.files.last?.id { Divider().padding(.leading, 54) }
                                }
                            }
                        }
                        Text("Ausgewählt: \(model.files.filter { model.selectedIDs.contains($0.id) }.count) Dateien · \(Format.bytes(model.selectedBytes))")
                            .font(Typo.footnote).monospacedDigit().foregroundStyle(Theme.secondaryInk)
                    }
                } else if !model.isScanning {
                    Card { EmptyState(symbol: "folder", title: "Gezielt statt pauschal", message: "Wähle beispielsweise Downloads, Dokumente oder einen Projektordner. Paketinhalte und versteckte Systemdateien werden übersprungen.") }
                }
                if let message = model.message { InlineMessage(text: message) }
            }
            .pagePadding()
        }
        .background(Theme.background)
        .alert("Dateien in den Papierkorb bewegen?", isPresented: $confirm) {
            Button("Abbrechen", role: .cancel) {}
            Button("\(Format.bytes(model.selectedBytes)) bewegen") { Task { await model.trashSelected() } }
        } message: { Text("Nur die ausgewählten Dateien werden bewegt.") }
    }

    private func binding(for file: FileEntry) -> Binding<Bool> {
        Binding(get: { model.selectedIDs.contains(file.id) }, set: { selected in
            if selected { model.selectedIDs.insert(file.id) } else { model.selectedIDs.remove(file.id) }
        })
    }
}
