import AppKit
import SwiftUI

struct StorageOverviewView: View {
    @EnvironmentObject private var appModel: AppModel
    @ObservedObject var model: StorageOverviewViewModel
    @Binding var selection: SidebarSection?

    private let home = FileManager.default.homeDirectoryForCurrentUser

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                PageHeader(
                    title: "Speicherübersicht",
                    subtitle: "Sift misst, welche Benutzerordner und Programmbereiche wie viel belegten Speicher verwenden. Nichts wird dabei verändert.",
                    symbol: "chart.pie"
                )

                overviewCard

                if model.isAnalyzing {
                    ScanActivityBanner(
                        title: model.activity?.title ?? "Speicher wird gemessen …",
                        detail: model.activity.map { "\($0.index) von \($0.total) Bereichen · nur lesbare Benutzerordner" },
                        startedAt: model.startedAt
                    )
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }

                if let report = model.report {
                    breakdown(report)
                } else if !model.isAnalyzing {
                    Card {
                        EmptyState(
                            symbol: "chart.pie",
                            title: "Noch keine Messung",
                            message: "Sift liest die belegten Blöcke in deinen Benutzerordnern. Das kann bei großen Foto- oder Videobibliotheken einen Moment dauern."
                        )
                        Button("Speicher jetzt messen", action: model.analyze)
                            .buttonStyle(PrimaryButtonStyle())
                            .padding(.top, 6)
                    }
                }

                if let error = model.errorMessage {
                    InlineMessage(text: error, symbol: "exclamationmark.triangle")
                }

                InlineMessage(
                    text: "Gemessen werden belegte Blöcke, nicht die Summe der Dateigrößen. APFS-Klone und Snapshots können Größen überlappen. Der graue Rest umfasst Systemdateien, andere Benutzer, versteckte Daten und nicht zugeordnete Ordner.",
                    symbol: "info.circle"
                )
            }
            .pagePadding()
            .animation(.easeInOut(duration: 0.2), value: model.isAnalyzing)
        }
        .background(Theme.background)
        .task { model.analyzeIfNeeded() }
        .onChange(of: model.report?.scannedAt) { _, _ in
            appModel.refreshStorage()
        }
    }

    private var overviewCard: some View {
        Card {
            HStack(spacing: 30) {
                StorageRing(
                    fraction: model.report?.usedFraction ?? appModel.storage?.usedFraction ?? 0,
                    usedText: Format.bytes(model.report?.usedBytes ?? appModel.storage?.usedBytes ?? 0),
                    freeText: Format.bytes(model.report?.freeBytes ?? appModel.storage?.freeBytes ?? 0),
                    size: 176
                )

                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text(model.report.map { "\(Format.bytes($0.freeBytes)) frei" }
                            ?? appModel.storage.map { "\(Format.bytes($0.freeBytes)) frei" }
                            ?? "Speicher wird gelesen")
                            .font(Typo.title2)
                            .monospacedDigit()
                            .foregroundStyle(Theme.ink)
                        Text("von \(Format.bytes(model.report?.totalBytes ?? appModel.storage?.totalBytes ?? 0))")
                            .font(Typo.caption)
                            .foregroundStyle(Theme.secondaryInk)
                    }

                    Divider()

                    HStack(spacing: 22) {
                        Metric(
                            value: Format.bytes(model.report?.measuredBytes ?? 0),
                            label: "In benannten Ordnern",
                            symbol: "internaldrive"
                        )
                        Metric(
                            value: Format.bytes(model.report?.residualBytes ?? 0),
                            label: "Nicht einzeln erfasst",
                            symbol: "questionmark.folder"
                        )
                    }

                    HStack(spacing: 10) {
                        Button {
                            selection = .cleanup
                        } label: {
                            Label("Speicher bereinigen", systemImage: "sparkles")
                        }
                        .buttonStyle(PrimaryButtonStyle())

                        Button(model.isAnalyzing ? "Abbrechen" : (model.report == nil ? "Jetzt messen" : "Neu messen")) {
                            if model.isAnalyzing {
                                model.cancel()
                            } else {
                                model.analyze()
                            }
                        }
                        .buttonStyle(SecondaryButtonStyle())

                        if let report = model.report {
                            Text("Gemessen \(Format.date(report.scannedAt))")
                                .font(Typo.caption2)
                                .foregroundStyle(Theme.tertiaryInk)
                        }
                    }
                }

                Spacer(minLength: 0)
            }
        }
    }

    @ViewBuilder
    private func breakdown(_ report: StorageOverviewReport) -> some View {
        VStack(spacing: 12) {
            SectionHeader(
                title: "Was belegt Platz?",
                detail: "\(Format.bytes(report.measuredBytes)) in \(model.visibleMeasurements.count) Bereichen"
            )

            Card(padding: 0) {
                VStack(spacing: 0) {
                    if model.visibleMeasurements.isEmpty {
                        EmptyState(
                            symbol: "folder",
                            title: "Keine messbaren Ordner",
                            message: "In den bekannten Benutzerordnern liegt derzeit kein belegter Speicher vor."
                        )
                    } else {
                        ForEach(model.visibleMeasurements) { measurement in
                            measurementRow(measurement, report: report)
                            Divider().padding(.leading, 72)
                        }
                    }

                    residualRow(report)
                }
            }
        }
    }

    private func measurementRow(_ measurement: StorageMeasurement, report: StorageOverviewReport) -> some View {
        Button {
            open(measurement.category)
        } label: {
            HStack(spacing: 14) {
                Image(systemName: measurement.category.symbol)
                    .font(Typo.headline)
                    .foregroundStyle(Theme.accent)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(Theme.fill))

                VStack(alignment: .leading, spacing: 7) {
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text(measurement.category.title)
                            .font(Typo.headline)
                            .foregroundStyle(Theme.ink)
                        Spacer(minLength: 8)
                        Text(Format.bytes(measurement.bytes))
                            .font(Typo.headline)
                            .monospacedDigit()
                            .foregroundStyle(Theme.ink)
                        Text(percentLabel(measurement.bytes, report: report))
                            .font(Typo.caption2)
                            .monospacedDigit()
                            .foregroundStyle(Theme.tertiaryInk)
                            .frame(width: 42, alignment: .trailing)
                    }

                    storageBar(
                        fraction: fraction(measurement.bytes, report: report),
                        color: Theme.accent
                    )

                    Text(measurement.isReadable ? measurement.category.detail : "Nicht lesbar oder nicht vorhanden")
                        .font(Typo.caption2)
                        .foregroundStyle(Theme.tertiaryInk)
                        .lineLimit(1)
                }

                VStack(alignment: .trailing, spacing: 4) {
                    Text(actionLabel(for: measurement.category.destination))
                        .font(Typo.caption)
                        .foregroundStyle(Theme.accent)
                    Image(systemName: "chevron.right")
                        .font(Typo.caption2)
                        .foregroundStyle(Theme.tertiaryInk)
                }
                .frame(width: 74, alignment: .trailing)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 14)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel("\(measurement.category.title), \(Format.bytes(measurement.bytes)), \(percentLabel(measurement.bytes, report: report))")
        .accessibilityHint(actionHint(for: measurement.category.destination))
    }

    private func residualRow(_ report: StorageOverviewReport) -> some View {
        HStack(spacing: 14) {
            Image(systemName: "questionmark.folder")
                .font(Typo.headline)
                .foregroundStyle(Theme.tertiaryInk)
                .frame(width: 40, height: 40)
                .background(Circle().fill(Theme.separator.opacity(0.25)))

            VStack(alignment: .leading, spacing: 7) {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text("Nicht einzeln erfasst")
                        .font(Typo.headline)
                        .foregroundStyle(Theme.ink)
                    Spacer(minLength: 8)
                    Text(Format.bytes(report.residualBytes))
                        .font(Typo.headline)
                        .monospacedDigit()
                        .foregroundStyle(Theme.ink)
                    Text(percentLabel(report.residualBytes, report: report))
                        .font(Typo.caption2)
                        .monospacedDigit()
                        .foregroundStyle(Theme.tertiaryInk)
                        .frame(width: 42, alignment: .trailing)
                }

                storageBar(
                    fraction: fraction(report.residualBytes, report: report),
                    color: Theme.tertiaryInk
                )

                Text("System, andere Benutzer, versteckte Daten und nicht zugeordnete Ordner.")
                    .font(Typo.caption2)
                    .foregroundStyle(Theme.tertiaryInk)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Nicht einzeln erfasst, \(Format.bytes(report.residualBytes))")
    }

    private func storageBar(fraction: Double, color: Color) -> some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.separator.opacity(0.35))
                Capsule()
                    .fill(color)
                    .frame(width: max(3, proxy.size.width * min(1, max(0, fraction))))
            }
        }
        .frame(height: 5)
    }

    private func fraction(_ bytes: Int64, report: StorageOverviewReport) -> Double {
        guard report.scaleBytes > 0 else { return 0 }
        return Double(bytes) / Double(report.scaleBytes)
    }

    private func percentLabel(_ bytes: Int64, report: StorageOverviewReport) -> String {
        guard report.usedBytes > 0 else { return "—" }
        let value = min(100, Int((Double(bytes) / Double(report.usedBytes) * 100).rounded()))
        return "\(value) %"
    }

    private func actionLabel(for destination: StorageCategoryDestination) -> String {
        switch destination {
        case .applications: "Verwalten"
        case .cleanup: "Bereinigen"
        case .largeFiles: "Ansehen"
        case .finder: "Im Finder"
        }
    }

    private func actionHint(for destination: StorageCategoryDestination) -> String {
        switch destination {
        case .applications: "Öffnet die Programmverwaltung"
        case .cleanup: "Öffnet die Bereinigung für diesen Ordner"
        case .largeFiles: "Öffnet die Dateiliste für diesen Ordner"
        case .finder: "Zeigt den Ordner im Finder"
        }
    }

    private func open(_ category: StorageCategory) {
        guard let url = category.primaryURL(home: home) else { return }
        switch category.destination {
        case .applications:
            selection = .applications
        case .cleanup:
            appModel.cleanup.prepareFolderScan(url)
            selection = .cleanup
        case .largeFiles:
            appModel.largeFiles.prepareFolder(url)
            selection = .largeFiles
        case .finder:
            NSWorkspace.shared.activateFileViewerSelecting([url])
        }
    }
}
