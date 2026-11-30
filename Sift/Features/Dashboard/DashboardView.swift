import SwiftUI

struct DashboardView: View {
    @EnvironmentObject private var model: AppModel
    @Binding var selection: SidebarSection?

    var body: some View {
        ScrollView {
            VStack(spacing: 26) {
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Dein Mac. Aufgeräumt.")
                            .font(Typo.largeTitle).foregroundStyle(Theme.ink)
                        Text("Klare Befunde. Deine Auswahl. Keine Wunderversprechen.")
                            .font(Typo.subheadline).foregroundStyle(Theme.secondaryInk)
                    }
                    Spacer()
                    Button {
                        selection = .cleanup
                    } label: {
                        Label("Mac prüfen", systemImage: "magnifyingglass")
                    }.buttonStyle(PrimaryButtonStyle())
                }

                Card {
                    HStack(spacing: 30) {
                        StorageRing(
                            fraction: model.storage?.usedFraction ?? 0,
                            usedText: model.storage.map { Format.bytes($0.usedBytes) } ?? "—",
                            freeText: model.storage.map { Format.bytes($0.freeBytes) } ?? "—",
                            size: 184
                        )
                        VStack(alignment: .leading, spacing: 20) {
                            VStack(alignment: .leading, spacing: 5) {
                                Text(model.storage.map { "\(Format.bytes($0.freeBytes)) frei" } ?? "Speicher wird gelesen")
                                    .font(Typo.title2).monospacedDigit().foregroundStyle(Theme.ink)
                                Text(model.storage.map { "von \(Format.bytes($0.totalBytes))" } ?? "Einen Moment")
                                    .font(Typo.caption).foregroundStyle(Theme.secondaryInk)
                            }
                            Divider()
                            HStack(spacing: 26) {
                                Metric(value: model.cleanup.report.map { Format.bytes($0.totalBytes) } ?? "—", label: "Bereinigung gefunden", symbol: "sparkles")
                                Metric(value: model.protection.lastScan == nil ? "—" : "\(model.protection.findings.count)", label: "Schutzhinweise", symbol: "shield")
                            }
                        }
                        Spacer(minLength: 0)
                    }
                }

                tipsSection
                toolsSection

                VStack(spacing: 14) {
                    MAByline()
                    Text("LOKAL · OFFEN · OHNE ABONNEMENT")
                        .font(Typo.label).tracking(1).foregroundStyle(Theme.tertiaryInk)
                }.padding(.top, 8)
            }.pagePadding()
        }
        .scrollIndicators(.hidden)
        .background(Theme.background)
    }

    @ViewBuilder
    private var tipsSection: some View {
        VStack(spacing: 12) {
            SectionHeader(title: "Persönliche Hinweise", detail: "Aus deinen lokalen Messwerten")
            let tips = CleanupTips.make(storage: model.storage, cleanup: model.cleanup.report, protectionCount: model.protection.lastScan == nil ? nil : model.protection.findings.count)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 250), spacing: 12)], spacing: 12) {
                ForEach(tips) { tip in
                    Card {
                        HStack(alignment: .top, spacing: 13) {
                            Image(systemName: tip.symbol).foregroundStyle(Theme.accent).frame(width: 24)
                            VStack(alignment: .leading, spacing: 5) {
                                Text(tip.title).font(Typo.headline).foregroundStyle(Theme.ink)
                                Text(tip.detail).font(Typo.caption).foregroundStyle(Theme.secondaryInk).fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }
            }
        }
    }

    private var toolsSection: some View {
        VStack(spacing: 12) {
            SectionHeader(title: "Direkt zu den Werkzeugen")
            Card(padding: 0) {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 0) {
                    tool(.storage, detail: "Was belegt wie viel Platz")
                    tool(.duplicates, detail: "Projekte und Fotos vergleichen")
                    tool(.largeFiles, detail: "Große und alte Dateien finden")
                    tool(.documentVersions, detail: "Alte Dokumentversionen prüfen")
                    tool(.applications, detail: "Programme restlos entfernen")
                    tool(.performance, detail: "Speicherfresser sauber beenden")
                    tool(.protection, detail: "Startobjekte und Downloads prüfen")
                    tool(.timeMachine, detail: "Lokale Schnappschüsse ausdünnen")
                }
            }
        }
    }

    private func tool(_ section: SidebarSection, detail: String) -> some View {
        Button { selection = section } label: {
            ToolRow(symbol: section.symbol, title: section.title, detail: detail)
        }.buttonStyle(PressableStyle())
    }
}

enum CleanupTips {
    static func make(storage: StorageSnapshot?, cleanup: CleanupReport?, protectionCount: Int?) -> [CleanupTip] {
        var tips: [CleanupTip] = []
        if let storage {
            let freeFraction = storage.totalBytes > 0 ? Double(storage.freeBytes) / Double(storage.totalBytes) : 1
            if freeFraction < 0.1 {
                tips.append(CleanupTip(id: "space", title: "Freier Speicher wird knapp", detail: "Weniger als 10 % sind frei. Beginne mit großen Dateien und alten Downloads.", symbol: "externaldrive"))
            } else {
                tips.append(CleanupTip(id: "space-ok", title: "Genug Luft auf dem Volume", detail: "\(Format.bytes(storage.freeBytes)) stehen für Updates, Caches und neue Projekte zur Verfügung.", symbol: "checkmark.circle"))
            }
        }
        if let cleanup, !cleanup.items.isEmpty {
            let largest = CleanupCategory.allCases.max { cleanup.bytes(for: $0) < cleanup.bytes(for: $1) }
            if let largest {
                tips.append(CleanupTip(id: "largest", title: "\(largest.title) zuerst prüfen", detail: "Diese Kategorie enthält mit \(Format.bytes(cleanup.bytes(for: largest))) derzeit das größte Bereinigungspotenzial.", symbol: largest.symbol))
            }
        } else {
            tips.append(CleanupTip(id: "scan", title: "Erste Bestandsaufnahme", detail: "Ein lokaler Scan zeigt, welche Benutzerdaten du sicher prüfen kannst. Nichts wird automatisch ausgewählt.", symbol: "sparkles"))
        }
        if let protectionCount {
            tips.append(CleanupTip(id: "protection", title: protectionCount == 0 ? "Keine offenen Schutzhinweise" : "\(protectionCount) Schutzhinweise prüfen", detail: protectionCount == 0 ? "Die lokalen Regeln melden keine Auffälligkeiten. XProtect bleibt zusätzlich aktiv." : "Lies Herkunft und Grund jedes Befunds, bevor du etwas entfernst.", symbol: "shield"))
        } else {
            tips.append(CleanupTip(id: "memory", title: "Langsamer Mac?", detail: "Prüfe den tatsächlichen Speicherverbrauch und beende nur Programme, deren Dokumente du gesichert hast.", symbol: "memorychip"))
        }
        return Array(tips.prefix(3))
    }
}
