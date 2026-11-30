import AppKit
import Combine
import Foundation

@MainActor
final class CleanupViewModel: ObservableObject {
    @Published private(set) var report: CleanupReport? {
        didSet { updateVisibleItems() }
    }
    @Published private(set) var visibleItems: [CleanableItem] = []
    @Published var selectedCategories = Set(CleanupCategory.allCases)
    @Published var selectedItemIDs: Set<String> = []
    @Published var categoryFilter: CleanupCategory? {
        didSet {
            updateVisibleItems()
            selectedItemIDs.formIntersection(Set(visibleItems.map(\.id)))
        }
    }
    @Published var scanScope: CleanupScanScope = .standardLocations {
        didSet {
            guard oldValue != scanScope else { return }
            cancelScan()
            resetResults()
        }
    }
    @Published var folderURL: URL? {
        didSet {
            guard oldValue != folderURL else { return }
            cancelScan()
            resetResults()
        }
    }
    @Published private(set) var isScanning = false
    @Published private(set) var isTrashing = false
    @Published private(set) var scanActivity = ""
    @Published private(set) var scanStartedAt: Date?
    @Published private(set) var trashCompleted = 0
    @Published private(set) var trashTotal = 0
    @Published var errorMessage: String?
    @Published var lastResultMessage: String?

    private var scanTask: Task<Void, Never>?
    private var activeScanID: UUID?
    private let scanner = CleanupScanner()
    private let trashService = TrashService()

    var selectedItems: [CleanableItem] {
        report?.items.filter { selectedItemIDs.contains($0.id) } ?? []
    }

    var selectedBytes: Int64 { selectedItems.reduce(0) { $0 + $1.sizeBytes } }

    var canScan: Bool {
        !isScanning && !selectedCategories.isEmpty && (scanScope == .standardLocations || folderURL != nil)
    }

    func prepareFolderScan(_ url: URL) {
        guard FileSafety.canScanFolder(url) else { return }
        scanScope = .folder
        folderURL = url
    }

    func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.prompt = "Auswählen"
        panel.message = "Wähle den Ordner, den Sift prüfen soll."
        panel.directoryURL = folderURL ?? FileManager.default.homeDirectoryForCurrentUser
        guard panel.runModal() == .OK, let url = panel.url else { return }
        guard FileSafety.canScanFolder(url) else {
            errorMessage = FileSafety.scanFolderErrorMessage(for: url)
            return
        }
        errorMessage = nil
        folderURL = url
    }

    func scan() {
        guard !isScanning else { return }
        if scanScope == .folder && folderURL == nil {
            errorMessage = "Wähle zuerst einen Ordner für den Scan."
            return
        }
        isScanning = true
        errorMessage = nil
        lastResultMessage = nil
        scanActivity = "Scan wird vorbereitet …"
        scanStartedAt = Date()
        trashCompleted = 0
        trashTotal = 0

        let running = Set(NSWorkspace.shared.runningApplications.compactMap(\.bundleIdentifier))
        let categories = selectedCategories
        let scope = scanScope
        let folder = folderURL
        let scanID = UUID()
        activeScanID = scanID

        scanTask = Task {
            do {
                let result = try await scanner.scan(
                    scope: scope,
                    folder: folder,
                    categories: categories,
                    runningBundleIdentifiers: running,
                    onActivity: { [weak self] activity in
                        Task { @MainActor [weak self] in
                            guard let self, self.isScanning, self.activeScanID == scanID else { return }
                            self.scanActivity = activity.title
                        }
                    }
                )
                guard !Task.isCancelled, activeScanID == scanID else { return }
                report = result
                selectedItemIDs = []
                scanActivity = ""
                scanStartedAt = nil
            } catch is CancellationError {
                // Cancellation keeps the last complete report.
                if activeScanID == scanID {
                    scanActivity = ""
                    scanStartedAt = nil
                }
            } catch {
                if activeScanID == scanID {
                    errorMessage = error.localizedDescription
                    scanActivity = ""
                    scanStartedAt = nil
                }
            }
            if activeScanID == scanID {
                isScanning = false
                activeScanID = nil
                scanTask = nil
            }
        }
    }

    func cancelScan() {
        scanTask?.cancel()
        scanTask = nil
        activeScanID = nil
        isScanning = false
        scanActivity = ""
        scanStartedAt = nil
    }

    func selectAllVisible() {
        selectedItemIDs.formUnion(visibleItems.map(\.id))
    }

    func select(category: CleanupCategory) {
        let ids = report?.items.filter { $0.category == category }.map(\.id) ?? []
        selectedItemIDs.formUnion(ids)
    }

    func clearSelection() {
        selectedItemIDs = []
    }

    func trashSelected() async {
        guard !selectedItems.isEmpty, !isTrashing else { return }
        isTrashing = true
        trashCompleted = 0
        trashTotal = selectedItems.count
        let selection = selectedItems
        let result = await trashService.trash(
            selection.map { ($0.url, $0.sizeBytes) },
            onProgress: { [weak self] done, total in
                Task { @MainActor [weak self] in
                    self?.trashCompleted = done
                    self?.trashTotal = total
                }
            }
        )
        let moved = Set(result.movedURLs.map(\.standardizedFileURL.path))
        if var current = report {
            current = CleanupReport(
                items: current.items.filter { !moved.contains($0.id) },
                scannedAt: current.scannedAt,
                wasTruncated: current.wasTruncated,
                sourceFolder: current.sourceFolder
            )
            report = current
        }
        selectedItemIDs.subtract(moved)
        lastResultMessage = "\(Format.bytes(result.movedBytes)) in den Papierkorb bewegt. Speicher wird erst nach dem Leeren frei."
        if !result.errors.isEmpty {
            errorMessage = result.errors.joined(separator: "\n")
        }
        isTrashing = false
        trashCompleted = 0
        trashTotal = 0
    }

    private func updateVisibleItems() {
        guard let report else {
            visibleItems = []
            return
        }
        if let categoryFilter {
            visibleItems = report.items.filter { $0.category == categoryFilter }
        } else {
            visibleItems = report.items
        }
    }

    private func resetResults() {
        report = nil
        selectedItemIDs = []
        lastResultMessage = nil
        errorMessage = nil
        scanActivity = ""
        scanStartedAt = nil
    }
}
