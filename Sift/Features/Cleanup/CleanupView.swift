import SwiftUI

struct CleanupView: View {
    @ObservedObject var model: CleanupViewModel
    @State private var showConfirmation = false

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                PageHeader(
                    title: "Speicher bereinigen",
                    subtitle: "Sift findet neu erstellbare Benutzerdaten und überflüssige Downloads. Du entscheidest, was in den Papierkorb darf.",
                    symbol: "sparkles"
                )

                scopeCard
                categoryCards
                scanControls

                if model.isScanning {
                    ScanActivityBanner(
                        title: model.scanActivity,
                        detail: model.scanScope == .folder ? "Nur der gewählte Ordner wird gelesen." : "Sift prüft nur sichere Benutzerorte.",
                        startedAt: model.scanStartedAt
                    )
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }

                if let report = model.report {
                    results(report)
                } else if !model.isScanning {
                    Card {
                        EmptyState(
                            symbol: "internaldrive",
                            title: "Bereit für die erste Prüfung",
                            message: "Caches laufender Programme werden ausgelassen. Sprachdateien in signierten Programmen verändert Sift nicht."
                        )
                    }
                }

                InlineMessage(
                    text: "Löschen heißt hier immer: in den Papierkorb bewegen. Der Speicher ist erst nach dem Leeren des Papierkorbs tatsächlich frei.",
                    symbol: "trash"
                )
            }
            .pagePadding()
            .animation(.easeInOut(duration: 0.2), value: model.isScanning)
        }
        .background(Theme.background)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if model.report != nil {
                actionBar
            }
        }
        .alert("Auswahl in den Papierkorb bewegen?", isPresented: $showConfirmation) {
            Button("Abbrechen", role: .cancel) {}
            Button("\(Format.bytes(model.selectedBytes)) bewegen") {
                Task { await model.trashSelected() }
            }
        } message: {
            Text("\(model.selectedItems.count) Objekte · \(Format.bytes(model.selectedBytes)) werden in den Papierkorb bewegt. Diese Auswahl lässt sich dort wiederherstellen.")
        }
        .alert("Hinweis", isPresented: errorBinding) {
            Button("OK") { model.errorMessage = nil }
        } message: {
            Text(model.errorMessage ?? "")
        }
    }

    private var scopeCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .center, spacing: 16) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Scan-Bereich").font(Typo.headline).foregroundStyle(Theme.ink)
                        Text("Durchsucht Sift die sicheren Standardorte oder nur einen Ordner deiner Wahl?")
                            .font(Typo.caption)
                            .foregroundStyle(Theme.secondaryInk)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 12)
                    Picker("Scan-Bereich", selection: $model.scanScope) {
                        ForEach(CleanupScanScope.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 270)
                    .disabled(model.isScanning)
                }

                if model.scanScope == .folder {
                    Divider()
                    HStack(spacing: 12) {
                        Button(model.folderURL == nil ? "Ordner auswählen" : "Ordner ändern", action: model.chooseFolder)
                            .buttonStyle(SecondaryButtonStyle())
                            .disabled(model.isScanning)
                        if let folder = model.folderURL {
                            Label(folder.path, systemImage: "folder")
                                .font(Typo.caption)
                                .foregroundStyle(Theme.secondaryInk)
                                .lineLimit(1)
                                .truncationMode(.middle)
                                .layoutPriority(1)
                        } else {
                            Text("Noch kein Ordner gewählt.")
                                .font(Typo.caption)
                                .foregroundStyle(Theme.tertiaryInk)
                        }
                        Spacer(minLength: 0)
                    }
                    Text("Sift liest nur diesen Ordner. Versteckte Dateien, Paketinhalte und symbolische Links werden übersprungen.")
                        .font(Typo.caption)
                        .foregroundStyle(Theme.secondaryInk)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    Text("Caches, Protokolle, abgebrochene Downloads und alte DMGs in deinen Benutzerordnern.")
                        .font(Typo.caption)
                        .foregroundStyle(Theme.secondaryInk)
                }
            }
        }
    }

    private var categoryCards: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 12)], spacing: 12) {
            ForEach(CleanupCategory.allCases) { category in
                let isSelected = model.selectedCategories.contains(category)
                Button {
                    if isSelected {
                        model.selectedCategories.remove(category)
                    } else {
                        model.selectedCategories.insert(category)
                    }
                } label: {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Image(systemName: category.symbol).foregroundStyle(Theme.accent)
                            Spacer()
                            Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(isSelected ? Theme.accent : Theme.tertiaryInk)
                        }
                        Text(category.title).font(Typo.headline).foregroundStyle(Theme.ink)
                        Text(category.detail).font(Typo.caption).foregroundStyle(Theme.secondaryInk).fixedSize(horizontal: false, vertical: true)
                        if let report = model.report {
                            Text("\(report.count(for: category)) Objekte · \(Format.bytes(report.bytes(for: category)))")
                                .font(Typo.caption2).monospacedDigit().foregroundStyle(Theme.tertiaryInk)
                        }
                    }
                    .padding(18)
                    .frame(maxWidth: .infinity, minHeight: 136, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 18).fill(Theme.card))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18)
                            .stroke(isSelected ? Theme.accent : Theme.separator.opacity(0.55), lineWidth: isSelected ? 1.5 : 1)
                    )
                    .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
                .buttonStyle(PressableStyle())
                .disabled(model.isScanning)
                .accessibilityHint("Aktiviert oder deaktiviert diese Scan-Kategorie")
                .accessibilityValue(isSelected ? "Aktiv" : "Inaktiv")
            }
        }
    }

    private var scanControls: some View {
        HStack(spacing: 12) {
            Button {
                model.scan()
            } label: {
                Label(scanButtonTitle, systemImage: "magnifyingglass")
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(!model.canScan)

            if model.isScanning {
                Button("Abbrechen", action: model.cancelScan)
                    .buttonStyle(SecondaryButtonStyle())
            }

            Spacer(minLength: 12)

            if let report = model.report {
                HStack(spacing: 6) {
                    Text("Gefunden:").font(Typo.footnote).foregroundStyle(Theme.secondaryInk)
                    Text(Format.bytes(report.totalBytes))
                        .font(Typo.headline)
                        .monospacedDigit()
                        .foregroundStyle(Theme.ink)
                        .contentTransition(.numericText())
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private var scanButtonTitle: String {
        if model.isScanning { return "Scan läuft …" }
        if model.scanScope == .folder { return "Ordner durchsuchen" }
        return model.report == nil ? "Mac durchsuchen" : "Erneut durchsuchen"
    }

    @ViewBuilder
    private func results(_ report: CleanupReport) -> some View {
        VStack(spacing: 12) {
            SectionHeader(
                title: "Gefundene Objekte",
                detail: resultsDetail(report)
            )

            if report.wasTruncated {
                InlineMessage(
                    text: "Der Ordnerscan wurde nach \(CleanupScanner.folderCandidateLimit.formatted()) Treffern begrenzt. Wähle einen engeren Ordner für vollständige Ergebnisse.",
                    symbol: "exclamationmark.triangle"
                )
            }

            HStack(spacing: 10) {
                Picker("Kategorie", selection: $model.categoryFilter) {
                    Text("Alle Kategorien").tag(CleanupCategory?.none)
                    ForEach(CleanupCategory.allCases) { Text($0.title).tag(CleanupCategory?.some($0)) }
                }
                .labelsHidden()
                .frame(width: 220)

                Spacer(minLength: 12)

                Button("Alle auswählen") {
                    model.selectAllVisible()
                }
                .disabled(model.visibleItems.isEmpty)
                .accessibilityHint("Wählt alle angezeigten Objekte aus")

                Button("Auswahl aufheben", action: model.clearSelection)
                    .disabled(model.selectedItemIDs.isEmpty)
            }
            .font(Typo.caption)

            Card(padding: 0) {
                if model.visibleItems.isEmpty {
                    EmptyState(
                        symbol: "checkmark.circle",
                        title: "Nichts zu bereinigen",
                        message: model.categoryFilter == nil
                            ? "Für diese Auswahl hat Sift keine geeigneten Objekte gefunden."
                            : "In dieser Kategorie hat Sift keine geeigneten Objekte gefunden."
                    )
                } else {
                    LazyVStack(spacing: 0) {
                        ForEach(model.visibleItems) { item in
                            HStack(spacing: 13) {
                                Toggle("", isOn: Binding(
                                    get: { model.selectedItemIDs.contains(item.id) },
                                    set: { selected in
                                        if selected { model.selectedItemIDs.insert(item.id) }
                                        else { model.selectedItemIDs.remove(item.id) }
                                    }
                                ))
                                .toggleStyle(.checkbox)
                                .labelsHidden()
                                .accessibilityLabel("\(item.name) auswählen")
                                Image(systemName: item.category.symbol).foregroundStyle(Theme.accent).frame(width: 22)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(item.name).font(Typo.body).foregroundStyle(Theme.ink).lineLimit(1)
                                    Text(item.url.deletingLastPathComponent().path)
                                        .font(Typo.caption2).foregroundStyle(Theme.tertiaryInk).lineLimit(1).truncationMode(.middle)
                                }
                                Spacer(minLength: 12)
                                VStack(alignment: .trailing, spacing: 3) {
                                    Text(Format.bytes(item.sizeBytes)).font(Typo.footnote).monospacedDigit().foregroundStyle(Theme.ink)
                                    Text(Format.date(item.modifiedAt)).font(Typo.caption2).foregroundStyle(Theme.tertiaryInk)
                                }
                            }
                            .padding(.horizontal, 18).padding(.vertical, 12)
                            if item.id != model.visibleItems.last?.id {
                                Divider().padding(.leading, 54)
                            }
                        }
                    }
                }
            }
        }
    }

    private func resultsDetail(_ report: CleanupReport) -> String {
        let source = report.sourceFolder?.lastPathComponent ?? "Standardorte"
        return "\(model.visibleItems.count) von \(report.items.count) · \(source) · \(Format.date(report.scannedAt))"
    }

    private var actionBar: some View {
        SelectionActionBar(
            count: model.selectedItems.count,
            bytes: model.selectedBytes,
            detail: model.isTrashing
                ? "\(model.trashCompleted) von \(model.trashTotal) bewegt …"
                : model.lastResultMessage,
            isBusy: model.isTrashing,
            actionTitle: "In den Papierkorb",
            onClear: model.clearSelection
        ) {
            showConfirmation = true
        }
    }

    private var errorBinding: Binding<Bool> {
        Binding(get: { model.errorMessage != nil }, set: { if !$0 { model.errorMessage = nil } })
    }
}
