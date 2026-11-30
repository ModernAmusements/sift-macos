import AppKit
import Combine
import Foundation

@MainActor
final class DuplicatesViewModel: ObservableObject {
    @Published var rootURL: URL?
    @Published var mode: DuplicateMode = .exact {
        didSet {
            guard oldValue != mode else { return }
            result = nil
            selectedIDs = []
            resultMessage = nil
            lastScanAt = nil
        }
    }
    @Published private(set) var result: DuplicateScanResult?
    @Published var selectedIDs: Set<String> = []
    @Published private(set) var isScanning = false
    @Published private(set) var isTrashing = false
    @Published private(set) var scanActivity = ""
    @Published private(set) var scanStartedAt: Date?
    @Published private(set) var lastScanAt: Date?
    @Published private(set) var trashCompleted = 0
    @Published private(set) var trashTotal = 0
    @Published var errorMessage: String?
    @Published var resultMessage: String?

    private var task: Task<Void, Never>?
    private var activeScanID: UUID?
    private let scanner = DuplicateScanner()
    private let trash = TrashService()

    var selectedBytes: Int64 {
        let files = result?.groups.flatMap(\.files) ?? []
        return files.filter { selectedIDs.contains($0.id) }.reduce(0) { $0 + $1.sizeBytes }
    }

    var selectedCount: Int { selectedIDs.count }

    func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = "Auswählen"
        panel.message = "Wähle einen Projekt-, Bilder- oder Dokumentenordner."
        panel.directoryURL = rootURL ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Pictures")
        guard panel.runModal() == .OK, let url = panel.url else { return }
        guard FileSafety.canScanFolder(url) else {
            errorMessage = "Systemordner werden aus Sicherheitsgründen nicht durchsucht. Wähle einen Benutzer- oder Projektordner."
            return
        }
        rootURL = url
        result = nil
        selectedIDs = []
        lastScanAt = nil
        resultMessage = nil
    }

    func scan() {
        guard let rootURL, !isScanning else { return }
        isScanning = true
        errorMessage = nil
        resultMessage = nil
        scanActivity = "Ordner wird gelesen …"
        scanStartedAt = Date()
        let mode = mode
        let scanID = UUID()
        activeScanID = scanID
        task = Task {
            do {
                let result = try await scanner.scan(
                    root: rootURL,
                    mode: mode,
                    onActivity: { [weak self] activity in
                        Task { @MainActor [weak self] in
                            guard let self, self.isScanning, self.activeScanID == scanID else { return }
                            self.scanActivity = activity.title
                        }
                    }
                )
                guard !Task.isCancelled, activeScanID == scanID else { return }
                self.result = result
                self.lastScanAt = Date()
                selectedIDs = []
            } catch is CancellationError {
            } catch {
                errorMessage = error.localizedDescription
            }
            if activeScanID == scanID {
                isScanning = false
                scanActivity = ""
                scanStartedAt = nil
                activeScanID = nil
            }
        }
    }

    func cancel() {
        task?.cancel()
        task = nil
        activeScanID = nil
        isScanning = false
        scanActivity = ""
        scanStartedAt = nil
    }

    func selectSuggested() {
        selectedIDs = Set(result?.groups.flatMap(\.suggestedFileIDs) ?? [])
    }

    func selectCopies(in group: DuplicateGroup) {
        selectedIDs.formUnion(group.suggestedFileIDs)
    }

    func clearSelection() {
        selectedIDs = []
    }

    func setSelected(_ id: String, selected: Bool) {
        if selected {
            selectedIDs.insert(id)
        } else {
            selectedIDs.remove(id)
        }
    }

    func trashSelected() async {
        let files = result?.groups.flatMap(\.files).filter { selectedIDs.contains($0.id) } ?? []
        guard !files.isEmpty, !isTrashing else { return }
        isTrashing = true
        trashCompleted = 0
        trashTotal = files.count
        let moved = await trash.trash(
            files.map { ($0.url, $0.sizeBytes) },
            onProgress: { [weak self] done, total in
                Task { @MainActor [weak self] in
                    self?.trashCompleted = done
                    self?.trashTotal = total
                }
            }
        )
        let paths = Set(moved.movedURLs.map(\.standardizedFileURL.path))
        if let result {
            let groups = result.groups.compactMap { group -> DuplicateGroup? in
                let remaining = group.files.filter { !paths.contains($0.id) }
                guard remaining.count > 1 else { return nil }
                return DuplicateGroup(id: group.id, files: remaining)
            }
            self.result = DuplicateScanResult(groups: groups, candidateCount: result.candidateCount, wasTruncated: result.wasTruncated)
        }
        selectedIDs.subtract(paths)
        resultMessage = "\(Format.bytes(moved.movedBytes)) in den Papierkorb bewegt."
        if !moved.errors.isEmpty { errorMessage = moved.errors.joined(separator: "\n") }
        isTrashing = false
        trashCompleted = 0
        trashTotal = 0
    }
}
