import AppKit
import SwiftUI

@MainActor
final class PerformanceViewModel: ObservableObject {
    @Published private(set) var snapshot: MemorySnapshot?
    @Published private(set) var apps: [AppMemory] = []
    @Published var selectedPIDs: Set<pid_t> = []
    @Published var autoRefresh = true
    @Published var message: String?
    private var timer: Timer?

    func start() {
        refresh()
        guard timer == nil else { return }
        timer = Timer.scheduledTimer(withTimeInterval: 3, repeats: true) { _ in
            Task { @MainActor in
                if self.autoRefresh { self.refresh() }
            }
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    func refresh() {
        snapshot = MemoryService.snapshot()
        apps = MemoryService.runningApplications()
        let active = Set(apps.map(\.id))
        selectedPIDs.formIntersection(active)
    }

    func canQuit(_ app: AppMemory) -> Bool {
        guard let identifier = app.bundleIdentifier else { return false }
        let protected = ["com.apple.finder", "com.apple.loginwindow", "com.apple.WindowServer", "dev.modernamusement.sift.macos"]
        return !protected.contains(identifier)
    }

    func quitSelected() {
        var names: [String] = []
        for app in apps where selectedPIDs.contains(app.id) && canQuit(app) {
            guard let running = NSRunningApplication(processIdentifier: app.id),
                  running.bundleIdentifier == app.bundleIdentifier else { continue }
            if running.terminate() { names.append(app.name) }
        }
        message = names.isEmpty ? "Keine Programme konnten beendet werden." : "Beenden angefordert: \(names.joined(separator: ", ")). Der Speicher wird nach dem tatsächlichen Beenden frei."
        selectedPIDs = []
        Task {
            try? await Task.sleep(for: .seconds(1))
            refresh()
        }
    }
}

struct PerformanceView: View {
    @StateObject private var model = PerformanceViewModel()
    @State private var confirm = false

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                PageHeader(title: "Arbeitsspeicher", subtitle: "Sieh, welche Programme Speicher belegen. Freigabe bedeutet bei Sift: ausgewählte Programme sauber beenden, nicht einen unsichtbaren Boost vortäuschen.", symbol: "memorychip")
                if let snapshot = model.snapshot {
                    Card {
                        HStack(spacing: 30) {
                            Metric(value: Format.bytes(Int64(snapshot.usedBytes)), label: "Belegt", symbol: "memorychip")
                            Metric(value: Format.bytes(Int64(snapshot.availableBytes)), label: "Verfügbar", symbol: "circle.dashed")
                            Metric(value: Format.bytes(Int64(snapshot.totalBytes)), label: "Installiert", symbol: "cpu")
                        }
                    }
                }
                HStack {
                    SectionHeader(title: "Programme nach Speicher", detail: "\(model.apps.count) Prozesse")
                    Spacer()
                    Toggle("Automatisch aktualisieren", isOn: Binding(get: { model.autoRefresh }, set: { _ in model.autoRefresh.toggle() })).toggleStyle(.checkbox).font(Typo.caption)
                    Button("Aktualisieren", action: model.refresh)
                }
                Card(padding: 0) {
                    LazyVStack(spacing: 0) {
                        ForEach(model.apps.prefix(50)) { app in
                            HStack(spacing: 14) {
                                Toggle("", isOn: Binding(get: { model.selectedPIDs.contains(app.id) }, set: { selected in
                                    if selected { model.selectedPIDs.insert(app.id) } else { model.selectedPIDs.remove(app.id) }
                                })).toggleStyle(.checkbox).labelsHidden().disabled(!model.canQuit(app))
                                if let bundle = app.bundleIdentifier, let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundle) {
                                    AppIconView(url: url, size: 32)
                                } else {
                                    Image(systemName: "app").frame(width: 32).foregroundStyle(Theme.tertiaryInk)
                                }
                                VStack(alignment: .leading) {
                                    Text(app.name).foregroundStyle(Theme.ink)
                                    Text(app.bundleIdentifier ?? "PID \(app.processIdentifier)").font(Typo.caption2).foregroundStyle(Theme.tertiaryInk)
                                }
                                Spacer()
                                Text(Format.bytes(Int64(app.bytes))).font(Typo.headline).monospacedDigit()
                            }.padding(.horizontal, 18).padding(.vertical, 10)
                            if app.id != model.apps.prefix(50).last?.id { Divider().padding(.leading, 64) }
                        }
                    }
                }
                HStack {
                    Text(model.selectedPIDs.isEmpty ? "Keine Programme ausgewählt" : "\(model.selectedPIDs.count) Programme ausgewählt")
                        .font(Typo.footnote).foregroundStyle(Theme.secondaryInk)
                    Spacer()
                    Button("Ausgewählte beenden") { confirm = true }.buttonStyle(PrimaryButtonStyle()).disabled(model.selectedPIDs.isEmpty)
                }
                if let message = model.message { InlineMessage(text: message) }
            }.pagePadding()
        }.background(Theme.background)
        .onAppear(perform: model.start)
        .onDisappear(perform: model.stop)
        .alert("Programme beenden?", isPresented: $confirm) {
            Button("Abbrechen", role: .cancel) {}
            Button("Beenden") { model.quitSelected() }
        } message: { Text("Ungesicherte Dokumente können verloren gehen. Sift sendet das normale Beenden-Signal und erzwingt nichts.") }
    }
}
