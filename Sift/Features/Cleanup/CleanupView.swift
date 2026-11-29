import SwiftUI

struct CleanupView: View {
    @ObservedObject var model: CleanupViewModel
    @State private var showConfirmation = false
    @State private var categoryFilter: CleanupCategory?

    private var visibleItems: [CleanableItem] {
        model.report?.items.filter { categoryFilter == nil || $0.category == categoryFilter } ?? []
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                PageHeader(
                    title: "Speicher bereinigen",
                    subtitle: "Sift findet neu erstellbare Benutzerdaten und überflüssige Downloads. Du entscheidest, was in den Papierkorb darf.",
                    symbol: "sparkles"
                )

                categoryCards

                HStack(spacing: 12) {
                    Button {
                        model.scan()
                    } label: {
                        Label(model.report == nil ? "Mac durchsuchen" : "Erneut durchsuchen", systemImage: "magnifyingglass")
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(model.isScanning || model.selectedCategories.isEmpty)

                    if model.isScanning {
                        Button("Abbrechen", action: model.cancelScan)
                            .buttonStyle(SecondaryButtonStyle())
                    }
                    Spacer()
                    if let report = model.report {
                        Text("Gefunden: \(Format.bytes(report.totalBytes))")
                            .font(Typo.headline).monospacedDigit().foregroundStyle(Theme.ink)
                    }
                }

                if model.isScanning {
                    HStack(spacing: 10) {
                        ProgressView().controlSize(.small)
                        Text("Sift prüft nur sichere Benutzerorte …")
                            .font(Typo.footnote).foregroundStyle(Theme.secondaryInk)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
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
        }
        .background(Theme.background)
        .alert("Auswahl in den Papierkorb bewegen?", isPresented: $showConfirmation) {
            Button("Abbrechen", role: .cancel) {}
            Button("\(Format.bytes(model.selectedBytes)) bewegen") {
                Task { await model.trashSelected() }
            }
        } message: {
            Text("\(model.selectedItems.count) Objekte werden in den Papierkorb bewegt. Diese Auswahl lässt sich dort wiederherstellen.")
        }
        .alert("Hinweis", isPresented: errorBinding) {
            Button("OK") { model.errorMessage = nil }
        } message: {
            Text(model.errorMessage ?? "")
        }
    }

    private var categoryCards: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 12)], spacing: 12) {
            ForEach(CleanupCategory.allCases) { category in
                Button {
                    if model.selectedCategories.contains(category) {
                        model.selectedCategories.remove(category)
                    } else {
                        model.selectedCategories.insert(category)
                    }
                } label: {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Image(systemName: category.symbol).foregroundStyle(Theme.accent)
                            Spacer()
                            Image(systemName: model.selectedCategories.contains(category) ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(model.selectedCategories.contains(category) ? Theme.accent : Theme.tertiaryInk)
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
                            .stroke(categoryFilter == category ? Theme.accent : .clear, lineWidth: 2)
                    )
                }
                .buttonStyle(PressableStyle())
                .accessibilityHint("Aktiviert oder deaktiviert diese Scan-Kategorie")
            }
        }
    }

    @ViewBuilder
    private func results(_ report: CleanupReport) -> some View {
        VStack(spacing: 12) {
            SectionHeader(title: "Gefundene Objekte", detail: "\(visibleItems.count) angezeigt")
            HStack {
                Picker("Kategorie", selection: $categoryFilter) {
                    Text("Alle Kategorien").tag(CleanupCategory?.none)
                    ForEach(CleanupCategory.allCases) { Text($0.title).tag(CleanupCategory?.some($0)) }
                }
                .labelsHidden()
                .frame(width: 220)
                Spacer()
                Button("Alle auswählen", action: model.selectAll).disabled(report.items.isEmpty)
                Button("Auswahl aufheben", action: model.clearSelection).disabled(model.selectedItemIDs.isEmpty)
            }
            .font(Typo.caption)

            Card(padding: 0) {
                if visibleItems.isEmpty {
                    EmptyState(symbol: "checkmark.circle", title: "Nichts zu bereinigen", message: "Für diese Auswahl hat Sift keine geeigneten Objekte gefunden.")
                } else {
                    LazyVStack(spacing: 0) {
                        ForEach(visibleItems) { item in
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
                            if item.id != visibleItems.last?.id { Divider().padding(.leading, 54) }
                        }
                    }
                }
            }

            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("\(model.selectedItems.count) ausgewählt").font(Typo.headline).foregroundStyle(Theme.ink)
                    if let message = model.lastResultMessage {
                        Text(message).font(Typo.caption).foregroundStyle(Theme.secondaryInk)
                    }
                }
                Spacer()
                Text(Format.bytes(model.selectedBytes)).font(Typo.title3).monospacedDigit().foregroundStyle(Theme.ink)
                Button {
                    showConfirmation = true
                } label: {
                    if model.isTrashing { ProgressView().controlSize(.small) }
                    Text("In den Papierkorb")
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(model.selectedItemIDs.isEmpty || model.isTrashing)
            }
        }
    }

    private var errorBinding: Binding<Bool> {
        Binding(get: { model.errorMessage != nil }, set: { if !$0 { model.errorMessage = nil } })
    }
}
