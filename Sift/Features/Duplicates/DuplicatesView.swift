import SwiftUI

struct DuplicatesView: View {
    @StateObject private var model = DuplicatesViewModel()
    @State private var confirmTrash = false

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                PageHeader(
                    title: "Duplikate",
                    subtitle: "Exakte Kopien werden per SHA-256 geprüft. Ähnliche Bilder erkennt Vision lokal und nur innerhalb desselben Tages.",
                    symbol: "square.on.square"
                )

                Card {
                    VStack(alignment: .leading, spacing: 16) {
                        HStack(spacing: 12) {
                            Button(model.rootURL == nil ? "Ordner auswählen" : "Anderen Ordner wählen", action: model.chooseFolder)
                                .buttonStyle(SecondaryButtonStyle())
                            if let root = model.rootURL {
                                Label(root.path, systemImage: "folder")
                                    .font(Typo.caption).foregroundStyle(Theme.secondaryInk)
                                    .lineLimit(1).truncationMode(.middle)
                            }
                            Spacer()
                        }
                        HStack {
                            Picker("Erkennung", selection: $model.mode) {
                                ForEach(DuplicateMode.allCases) { Text($0.title).tag($0) }
                            }
                            .pickerStyle(.segmented)
                            .frame(maxWidth: 380)
                            .onChange(of: model.mode) { _, _ in
                                model.resultMessage = nil
                            }
                            Spacer()
                            Button {
                                model.scan()
                            } label: {
                                Label("Durchsuchen", systemImage: "magnifyingglass")
                            }
                            .buttonStyle(PrimaryButtonStyle())
                            .disabled(model.rootURL == nil || model.isScanning)
                            if model.isScanning { Button("Abbrechen", action: model.cancel) }
                        }
                        if model.isScanning {
                            HStack(spacing: 10) {
                                ProgressView().controlSize(.small)
                                Text(model.mode == .exact ? "Dateigrößen und Inhalte werden verglichen …" : "Bildmerkmale werden lokal verglichen …")
                                    .font(Typo.caption).foregroundStyle(Theme.secondaryInk)
                            }
                        }
                    }
                }

                if let result = model.result {
                    summary(result)
                    if result.groups.isEmpty {
                        Card { EmptyState(symbol: "checkmark.circle", title: "Keine Gruppen gefunden", message: "Im ausgewählten Ordner fand Sift keine passenden Dateien.") }
                    } else {
                        HStack {
                            Button("Empfohlene Kopien auswählen", action: model.selectSuggested)
                            Button("Auswahl aufheben") { model.selectedIDs = [] }
                            Spacer()
                            Text("\(model.selectedIDs.count) Dateien · \(Format.bytes(model.selectedBytes))")
                                .font(Typo.footnote).monospacedDigit().foregroundStyle(Theme.secondaryInk)
                            Button("In den Papierkorb") { confirmTrash = true }
                                .buttonStyle(PrimaryButtonStyle())
                                .disabled(model.selectedIDs.isEmpty || model.isTrashing)
                        }
                        .font(Typo.caption)
                        ForEach(result.groups) { group in
                            groupCard(group)
                        }
                        if let message = model.resultMessage {
                            InlineMessage(text: message, symbol: "trash")
                        }
                    }
                } else if !model.isScanning {
                    Card {
                        EmptyState(
                            symbol: "folder.badge.questionmark",
                            title: "Nur der Ordner, den du freigibst",
                            message: "Sift durchsucht weder deine gesamte Festplatte noch andere Programme. Älteste Datei bleibt bei der empfohlenen Auswahl erhalten."
                        )
                    }
                }
            }
            .pagePadding()
        }
        .background(Theme.background)
        .alert("Duplikate in den Papierkorb bewegen?", isPresented: $confirmTrash) {
            Button("Abbrechen", role: .cancel) {}
            Button("\(Format.bytes(model.selectedBytes)) bewegen") { Task { await model.trashSelected() } }
        } message: {
            Text("Prüfe die Auswahl. Sift bewegt nur markierte Dateien in den Papierkorb.")
        }
        .alert("Hinweis", isPresented: Binding(get: { model.errorMessage != nil }, set: { if !$0 { model.errorMessage = nil } })) {
            Button("OK") { model.errorMessage = nil }
        } message: { Text(model.errorMessage ?? "") }
    }

    private func summary(_ result: DuplicateScanResult) -> some View {
        Card {
            HStack(spacing: 28) {
                Metric(value: "\(result.groups.count)", label: "Gruppen", symbol: "square.stack.3d.up")
                Metric(value: Format.bytes(result.groups.reduce(0) { $0 + $1.redundantBytes }), label: "Potenziell überflüssig", symbol: "internaldrive")
                Metric(value: "\(result.candidateCount)", label: model.mode == .exact ? "Dateien geprüft" : "Bilder gefunden", symbol: "doc.on.doc")
            }
            if result.wasTruncated {
                InlineMessage(text: model.mode == .exact
                    ? "Der Scan wurde nach \(DuplicateScanner.exactCandidateLimit.formatted()) Dateien begrenzt. Wähle einen kleineren Ordner für vollständige Ergebnisse."
                    : "Für eine begrenzte Vision-Analyse wurden die ersten 400 geeigneten Bilder verglichen. Wähle einen kleineren Ordner für vollständige Ergebnisse.")
            }
        }
    }

    private func groupCard(_ group: DuplicateGroup) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("\(group.files.count) Dateien").font(Typo.headline).foregroundStyle(Theme.ink)
                    Spacer()
                    Text("\(Format.bytes(group.redundantBytes)) als Kopien").font(Typo.caption).foregroundStyle(Theme.secondaryInk)
                }
                ForEach(group.files) { file in
                    HStack(spacing: 14) {
                        Toggle("", isOn: Binding(
                            get: { model.selectedIDs.contains(file.id) },
                            set: { selected in
                                if selected { model.selectedIDs.insert(file.id) }
                                else { model.selectedIDs.remove(file.id) }
                            }
                        ))
                        .toggleStyle(.checkbox).labelsHidden()
                        .accessibilityLabel("\(file.name) auswählen")
                        ImageThumbnail(url: file.url, size: 60)
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(file.name).font(Typo.body).foregroundStyle(Theme.ink).lineLimit(1)
                                if file.id == group.files.first?.id {
                                    Text("BEHALTEN").font(Typo.caption2).tracking(0.7).foregroundStyle(Theme.accent)
                                }
                            }
                            Text(file.url.deletingLastPathComponent().path).font(Typo.caption2).foregroundStyle(Theme.tertiaryInk).lineLimit(1).truncationMode(.middle)
                        }
                        Spacer()
                        VStack(alignment: .trailing) {
                            Text(Format.bytes(file.sizeBytes)).font(Typo.footnote).monospacedDigit()
                            Text(Format.date(file.modifiedAt)).font(Typo.caption2).foregroundStyle(Theme.tertiaryInk)
                        }
                    }
                }
            }
        }
    }
}
