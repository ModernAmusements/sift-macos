import Combine
import Foundation

@MainActor
final class ProtectionViewModel: ObservableObject {
    @Published private(set) var findings: [ProtectionFinding] = []
    @Published var selectedIDs: Set<String> = []
    @Published private(set) var isScanning = false
    @Published private(set) var scanStartedAt: Date?
    @Published private(set) var lastScan: Date?
    @Published var backgroundEnabled = UserDefaults.standard.bool(forKey: "backgroundProtection") {
        didSet {
            UserDefaults.standard.set(backgroundEnabled, forKey: "backgroundProtection")
            configureMonitoring()
        }
    }
    @Published var realTimeEnabled = UserDefaults.standard.bool(forKey: "realTimeProtection") {
        didSet {
            UserDefaults.standard.set(realTimeEnabled, forKey: "realTimeProtection")
            configureMonitoring()
        }
    }
    @Published var message: String?

    private let scanner = ProtectionScanner()
    private let trash = TrashService()
    private let directoryMonitor = DirectoryMonitor()
    private var timer: Timer?
    private var scanTask: Task<Void, Never>?
    private var pendingEventTask: Task<Void, Never>?

    func startMonitoringIfNeeded() {
        configureMonitoring()
    }

    func scan(manual: Bool = true) {
        guard !isScanning else { return }
        isScanning = true
        scanStartedAt = Date()
        if manual { message = nil }
        scanTask = Task {
            do {
                let result = try await scanner.scan()
                guard !Task.isCancelled else { return }
                findings = result
                selectedIDs = []
                lastScan = Date()
            } catch is CancellationError {
            } catch {
                if manual { message = error.localizedDescription }
            }
            if !Task.isCancelled {
                isScanning = false
                scanStartedAt = nil
            }
        }
    }

    func cancelScan() {
        scanTask?.cancel()
        scanTask = nil
        isScanning = false
        scanStartedAt = nil
    }

    func selectAll() {
        selectedIDs = Set(findings.map(\.id))
    }

    func clearSelection() {
        selectedIDs = []
    }

    func trashSelected() async {
        let selected = findings.filter { selectedIDs.contains($0.id) }
        guard !selected.isEmpty else { return }
        let result = await trash.trash(selected.map { ($0.url, 0) })
        let paths = Set(result.movedURLs.map(\.standardizedFileURL.path))
        findings.removeAll { paths.contains($0.url.standardizedFileURL.path) }
        selectedIDs = []
        message = "\(result.movedURLs.count) Objekte in den Papierkorb bewegt. Bereits laufende Prozesse müssen gegebenenfalls separat beendet werden."
        if !result.errors.isEmpty { message = result.errors.joined(separator: "\n") }
    }

    private func configureMonitoring() {
        timer?.invalidate()
        timer = nil
        directoryMonitor.stop()
        pendingEventTask?.cancel()

        if backgroundEnabled {
            timer = Timer.scheduledTimer(withTimeInterval: 30 * 60, repeats: true) { _ in
                Task { @MainActor in self.scan(manual: false) }
            }
        }

        if realTimeEnabled {
            let home = FileManager.default.homeDirectoryForCurrentUser
            directoryMonitor.start(urls: [
                home.appendingPathComponent("Library/LaunchAgents"),
                home.appendingPathComponent("Downloads")
            ]) {
                Task { @MainActor in
                    self.pendingEventTask?.cancel()
                    self.pendingEventTask = Task {
                        try? await Task.sleep(for: .seconds(2))
                        guard !Task.isCancelled else { return }
                        self.scan(manual: false)
                    }
                }
            }
        }
    }
}
