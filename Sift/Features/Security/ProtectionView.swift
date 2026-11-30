import SwiftUI

struct ProtectionView: View {
    @ObservedObject var model: ProtectionViewModel
    @State private var confirm = false

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                PageHeader(title: "Schutz", subtitle: "Lokale Prüfung auf riskante Startobjekte und von Gatekeeper abgelehnte Downloads. Befunde sind Prüfhinweise, keine erfundene Virendiagnose.", symbol: "shield.lefthalf.filled")
                Card {
                    HStack(spacing: 30) {
                        Metric(value: model.lastScan == nil ? "—" : "\(model.findings.count)", label: "Prüfhinweise", symbol: "shield")
                        Metric(value: model.lastScan.map { $0.formatted(date: .omitted, time: .shortened) } ?? "Noch nicht", label: "Letzte Prüfung", symbol: "clock")
                        Spacer()
                        Button(model.lastScan == nil ? "Jetzt prüfen" : "Erneut prüfen") { model.scan() }
                            .buttonStyle(PrimaryButtonStyle()).disabled(model.isScanning)
                        if model.isScanning {
                            Button("Abbrechen", action: model.cancelScan)
                                .buttonStyle(SecondaryButtonStyle())
                        }
                    }
                }
                if model.isScanning {
                    ScanActivityBanner(
                        title: "Lokale Schutzhinweise werden geprüft …",
                        detail: "Gatekeeper und Startobjekte in deinem Benutzerkonto.",
                        startedAt: model.scanStartedAt
                    )
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
                Card {
                    VStack(spacing: 18) {
                        Toggle(isOn: $model.realTimeEnabled) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Echtzeitüberwachung").font(Typo.headline)
                                Text("Überwacht Downloads und Benutzer-LaunchAgents auf Änderungen, solange Sift läuft.").font(Typo.caption).foregroundStyle(Theme.secondaryInk)
                            }
                        }.toggleStyle(.switch)
                        Divider()
                        Toggle(isOn: $model.backgroundEnabled) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Hintergrundprüfung").font(Typo.headline)
                                Text("Wiederholt die lokale Prüfung alle 30 Minuten, solange Sift geöffnet ist. Kein versteckter Daemon.").font(Typo.caption).foregroundStyle(Theme.secondaryInk)
                            }
                        }.toggleStyle(.switch)
                    }
                }
                if model.lastScan != nil {
                    HStack(spacing: 10) {
                        SectionHeader(title: "Befunde", detail: "\(model.findings.count)")
                        Spacer(minLength: 12)
                        Button("Alle auswählen") { model.selectAll() }
                            .disabled(model.findings.isEmpty)
                        Button("Auswahl aufheben", action: model.clearSelection)
                            .disabled(model.selectedIDs.isEmpty)
                        Button("Auswahl in den Papierkorb") { confirm = true }
                            .buttonStyle(PrimaryButtonStyle())
                            .disabled(model.selectedIDs.isEmpty)
                    }
                    .font(Typo.caption)
                    if model.findings.isEmpty {
                        Card { EmptyState(symbol: "checkmark.shield", title: "Keine Prüfhinweise", message: "Die lokalen Regeln fanden keine Auffälligkeiten. Das ist kein vollständiger Virenscan und kein Ersatz für Apple XProtect oder ein geprüftes Sicherheitsprodukt.") }
                    } else {
                        ForEach(model.findings) { finding in
                            Card {
                                HStack(alignment: .top, spacing: 14) {
                                    Toggle("", isOn: Binding(get: { model.selectedIDs.contains(finding.id) }, set: { selected in
                                        if selected { model.selectedIDs.insert(finding.id) } else { model.selectedIDs.remove(finding.id) }
                                    })).toggleStyle(.checkbox).labelsHidden()
                                    Image(systemName: finding.severity == .warning ? "exclamationmark.triangle" : "magnifyingglass").foregroundStyle(Theme.accent)
                                    VStack(alignment: .leading, spacing: 6) {
                                        Text(finding.title).font(Typo.headline).foregroundStyle(Theme.ink)
                                        Text(finding.reason).font(Typo.caption).foregroundStyle(Theme.secondaryInk).fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
                                        Text(finding.url.path).font(Typo.caption2).foregroundStyle(Theme.tertiaryInk).lineLimit(2).textSelection(.enabled)
                                    }
                                }
                            }
                        }
                    }
                } else if !model.isScanning {
                    Card { EmptyState(symbol: "shield", title: "Prüfen statt versprechen", message: "Sift besitzt keine Cloud-Virendatenbank und nennt keine Datei ohne belastbaren Befund Malware. Apples XProtect bleibt unverändert aktiv.") }
                }
                if let message = model.message { InlineMessage(text: message) }
            }
            .pagePadding()
            .animation(.easeInOut(duration: 0.2), value: model.isScanning)
        }.background(Theme.background)
        .task { model.startMonitoringIfNeeded() }
        .alert("Befunde in den Papierkorb bewegen?", isPresented: $confirm) {
            Button("Abbrechen", role: .cancel) {}
            Button("In den Papierkorb") { Task { await model.trashSelected() } }
        } message: { Text("Prüfe jeden Befund. Ein ungewöhnlicher Speicherort allein beweist keine Schadsoftware.") }
    }
}
