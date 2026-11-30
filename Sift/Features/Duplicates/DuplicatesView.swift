import SwiftUI

struct DuplicatesView: View {
    @ObservedObject var model: DuplicatesViewModel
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
                                .disabled(model.isScanning || model.isTrashing)
                            if let root = model.rootURL {
                                Label(root.path, systemImage: "folder")
                                    .font(Typo.caption).foregroundStyle(Theme.secondaryInk)
                                    .lineLimit(1).truncationMode(.middle)
                                    .layoutPriority(1)
                            } else {
                                Text("Wähle einen Projekt-, Bilder- oder Dokumentenordner.")
                                    .font(Typo.caption).foregroundStyle(Theme.tertiaryInk)
                            }
                            Spacer(minLength: 8)
                        }

                        Divider()

                        HStack(spacing: 12) {
                            Picker("Erkennung", selection: $model.mode) {
                                ForEach(DuplicateMode.allCases) { Text($0.title).tag($0) }
                            }
                            .pickerStyle(.segmented)
                            .labelsHidden()
                            .frame(maxWidth: 380)
                            .disabled(model.isScanning || model.isTrashing)
                            Spacer(minLength: 8)
                            Button {
                                model.scan()
                            } label: {
                                Label("Durchsuchen", systemImage: "magnifyingglass")
                            }
                            .buttonStyle(PrimaryButtonStyle())
                            .disabled(model.rootURL == nil || model.isScanning || model.isTrashing)
                            if model.isScanning {
                                Button("Abbrechen", action: model.cancel)
                                    .buttonStyle(SecondaryButtonStyle())
                            }
                        }
                    }
                }

                if model.isScanning {
                    ScanActivityBanner(
                        title: model.scanActivity,
                        detail: model.rootURL.map { "Ordner: \($0.lastPathComponent)" } ?? "Lokaler Vergleich",
                        startedAt: model.scanStartedAt
                    )
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }

                if let result = model.result {
                    summary(result)
                    if result.groups.isEmpty {
                        Card { EmptyState(symbol: "checkmark.circle", title: "Keine Gruppen gefunden", message: "Im ausgewählten Ordner fand Sift keine passenden Dateien.") }
                    } else {
                        HStack(spacing: 10) {
                            Button("Empfohlene Kopien auswählen", action: model.selectSuggested)
                                .disabled(model.isTrashing)
                            Button("Auswahl aufheben", action: model.clearSelection)
                                .disabled(model.selectedIDs.isEmpty || model.isTrashing)
                            Spacer(minLength: 12)
                            Text("\(model.selectedIDs.count) Dateien ausgewählt")
                                .font(Typo.footnote).monospacedDigit().foregroundStyle(Theme.secondaryInk)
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
            .animation(.easeInOut(duration: 0.2), value: model.isScanning)
        }
        .background(Theme.background)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if model.result != nil {
                SelectionActionBar(
                    count: model.selectedIDs.count,
                    bytes: model.selectedBytes,
                    detail: model.isTrashing
                        ? "\(model.trashCompleted) von \(model.trashTotal) bewegt …"
                        : model.resultMessage,
                    isBusy: model.isTrashing,
                    actionTitle: "In den Papierkorb",
                    onClear: { model.clearSelection() }
                ) {
                    confirmTrash = true
                }
            }
        }
        .alert("Duplikate in den Papierkorb bewegen?", isPresented: $confirmTrash) {
            Button("Abbrechen", role: .cancel) {}
            Button("\(Format.bytes(model.selectedBytes)) bewegen") { Task { await model.trashSelected() } }
        } message: {
            Text("\(model.selectedIDs.count) Dateien · \(Format.bytes(model.selectedBytes)) werden in den Papierkorb bewegt. Prüfe die Auswahl vor dem Fortfahren.")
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
                HStack(spacing: 12) {
                    Text("\(group.files.count) Dateien").font(Typo.headline).foregroundStyle(Theme.ink)
                    Spacer(minLength: 12)
                    Text("\(Format.bytes(group.redundantBytes)) als Kopien").font(Typo.caption).foregroundStyle(Theme.secondaryInk)
                    Button("Kopien auswählen") { model.selectCopies(in: group) }
                        .buttonStyle(.plain)
                        .font(Typo.caption)
                        .foregroundStyle(Theme.accent)
                        .disabled(model.isTrashing)
                        .accessibilityHint("Wählt alle Dateien dieser Gruppe außer der ältesten aus")
                }
                ForEach(group.files) { file in
                    HStack(spacing: 14) {
                        Toggle("", isOn: Binding(
                            get: { model.selectedIDs.contains(file.id) },
                            set: { model.setSelected(file.id, selected: $0) }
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
