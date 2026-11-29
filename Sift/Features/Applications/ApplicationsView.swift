import AppKit
import SwiftUI

@MainActor
final class ApplicationsViewModel: ObservableObject {
    @Published private(set) var apps: [InstalledApp] = []
    @Published var search = ""
    @Published private(set) var isLoading = false
    @Published private(set) var isUninstalling = false
    @Published var message: String?
    @Published var related: [RelatedAppFile] = []
    @Published var includeRelated = false

    private let service = ApplicationService()
    private let trash = TrashService()

    var filteredApps: [InstalledApp] {
        guard !search.isEmpty else { return apps }
        return apps.filter { $0.name.localizedCaseInsensitiveContains(search) || $0.bundleIdentifier.localizedCaseInsensitiveContains(search) }
    }

    func load() {
        guard !isLoading else { return }
        isLoading = true
        Task {
            do { apps = try await service.installedApplications() }
            catch { message = error.localizedDescription }
            isLoading = false
        }
    }

    func prepareUninstall(_ app: InstalledApp) async {
        related = await service.relatedFiles(for: app)
        includeRelated = false
    }

    func uninstall(_ app: InstalledApp) async {
        guard app.canUninstall, !isUninstalling else { return }
        if NSWorkspace.shared.runningApplications.contains(where: { $0.bundleIdentifier == app.bundleIdentifier }) {
            message = "\(app.name) läuft gerade. Beende das Programm zuerst."
            return
        }
        isUninstalling = true
        var targets = [(app.url, app.sizeBytes)]
        if includeRelated { targets.append(contentsOf: related.map { ($0.url, $0.sizeBytes) }) }
        let result = await trash.trash(targets)
        if result.movedURLs.contains(where: { $0.standardizedFileURL.path == app.id }) {
            apps.removeAll { $0.id == app.id }
        }
        message = "\(Format.bytes(result.movedBytes)) in den Papierkorb bewegt."
        if !result.errors.isEmpty { message = result.errors.joined(separator: "\n") }
        related = []
        includeRelated = false
        isUninstalling = false
    }
}

struct ApplicationsView: View {
    @StateObject private var model = ApplicationsViewModel()
    @State private var selectedApp: InstalledApp?
    @State private var confirmApp: InstalledApp?

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 24) {
                    PageHeader(title: "Programme", subtitle: "Deinstalliere Drittanbieter-Programme und optional ihre eindeutig zugeordneten Benutzerdaten.", symbol: "square.stack.3d.up")
                    HStack {
                        Metric(value: "\(model.apps.count)", label: "Programme", symbol: "square.grid.2x2")
                        Spacer()
                        TextField("Programme suchen", text: $model.search)
                            .textFieldStyle(.roundedBorder)
                            .frame(maxWidth: 300)
                            .accessibilityLabel("Programme suchen")
                        Button("Neu laden", action: model.load).disabled(model.isLoading)
                    }
                    if model.isLoading && model.apps.isEmpty {
                        HStack { ProgressView().controlSize(.small); Text("Programme und Größen werden gelesen …").foregroundStyle(Theme.secondaryInk) }
                    }
                    if let message = model.message { InlineMessage(text: message) }
                }.pagePadding()
            }
            .frame(maxHeight: 210)

            Card(padding: 0) {
                if model.filteredApps.isEmpty && !model.isLoading {
                    EmptyState(symbol: "square.stack", title: "Keine Programme gefunden", message: "Passe die Suche an oder lade die Programmliste neu.")
                } else {
                    ScrollView {
                        LazyVStack(spacing: 0) {
                            ForEach(model.filteredApps) { app in
                                HStack(spacing: 14) {
                                    AppIconView(url: app.url)
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(app.name).font(Typo.body).foregroundStyle(Theme.ink)
                                        Text(app.bundleIdentifier).font(Typo.caption2).foregroundStyle(Theme.tertiaryInk).lineLimit(1)
                                        if app.hasAppStoreReceipt { Text("App Store").font(Typo.caption2).foregroundStyle(Theme.accent) }
                                    }
                                    Spacer()
                                    VStack(alignment: .trailing, spacing: 3) {
                                        Text(Format.bytes(app.sizeBytes)).font(Typo.footnote).monospacedDigit()
                                        Text("Version \(app.version)").font(Typo.caption2).foregroundStyle(Theme.secondaryInk)
                                    }
                                    Button("Deinstallieren") {
                                        selectedApp = app
                                        Task {
                                            await model.prepareUninstall(app)
                                            confirmApp = app
                                        }
                                    }
                                    .buttonStyle(SecondaryButtonStyle())
                                    .disabled(!app.canUninstall || model.isUninstalling)
                                    .help(app.canUninstall ? "Programm prüfen und deinstallieren" : "Apple-Systemprogramme sind geschützt")
                                }
                                .padding(.horizontal, 20).padding(.vertical, 12)
                                if app.id != model.filteredApps.last?.id { Divider().padding(.leading, 76) }
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, Theme.margin).padding(.bottom, 28)
        }
        .background(Theme.background)
        .task { if model.apps.isEmpty { model.load() } }
        .sheet(item: $confirmApp) { app in
            VStack(alignment: .leading, spacing: 20) {
                HStack(spacing: 14) {
                    AppIconView(url: app.url, size: 54)
                    VStack(alignment: .leading) {
                        Text("\(app.name) deinstallieren").font(Typo.title2)
                        Text(Format.bytes(app.sizeBytes)).font(Typo.caption).foregroundStyle(Theme.secondaryInk)
                    }
                }
                Text("Das Programm wird in den Papierkorb bewegt. Starte es nicht während dieses Vorgangs.")
                    .font(Typo.body).foregroundStyle(Theme.secondaryInk).fixedSize(horizontal: false, vertical: true)
                Toggle(isOn: $model.includeRelated) {
                    VStack(alignment: .leading) {
                        Text("Zugehörige Benutzerdaten ebenfalls bewegen")
                        Text("\(model.related.count) Orte · \(Format.bytes(model.related.reduce(0) { $0 + $1.sizeBytes }))")
                            .font(Typo.caption).foregroundStyle(Theme.secondaryInk)
                    }
                }.disabled(model.related.isEmpty)
                if !model.related.isEmpty {
                    List(model.related) { item in
                        HStack {
                            Text(item.url.deletingLastPathComponent().lastPathComponent + "/" + item.url.lastPathComponent).lineLimit(1)
                            Spacer()
                            Text(Format.bytes(item.sizeBytes)).foregroundStyle(Theme.secondaryInk)
                        }.font(Typo.caption)
                    }.frame(height: min(180, CGFloat(max(1, model.related.count)) * 28))
                }
                HStack {
                    Button("Abbrechen", role: .cancel) { confirmApp = nil }
                    Spacer()
                    Button("In den Papierkorb") {
                        let target = app
                        confirmApp = nil
                        Task { await model.uninstall(target) }
                    }.buttonStyle(PrimaryButtonStyle())
                }
            }
            .padding(28).frame(width: 540)
        }
    }
}
