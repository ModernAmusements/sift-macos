import AppKit
import Combine
import Foundation

@MainActor
final class CleanupViewModel: ObservableObject {
    @Published private(set) var report: CleanupReport?
    @Published var selectedCategories = Set(CleanupCategory.allCases)
    @Published var selectedItemIDs: Set<String> = []
    @Published private(set) var isScanning = false
    @Published private(set) var isTrashing = false
    @Published var errorMessage: String?
    @Published var lastResultMessage: String?

    private var scanTask: Task<Void, Never>?
    private let scanner = CleanupScanner()
    private let trashService = TrashService()

    var selectedItems: [CleanableItem] {
        report?.items.filter { selectedItemIDs.contains($0.id) } ?? []
    }

    var selectedBytes: Int64 { selectedItems.reduce(0) { $0 + $1.sizeBytes } }

    func scan() {
        guard !isScanning else { return }
        isScanning = true
        errorMessage = nil
        lastResultMessage = nil
        let running = Set(NSWorkspace.shared.runningApplications.compactMap(\.bundleIdentifier))
        let categories = selectedCategories
        scanTask = Task {
            do {
                let result = try await scanner.scan(categories: categories, runningBundleIdentifiers: running)
                guard !Task.isCancelled else { return }
                report = result
                selectedItemIDs = []
            } catch is CancellationError {
                // Cancellation keeps the last complete report.
            } catch {
                errorMessage = error.localizedDescription
            }
            isScanning = false
        }
    }

    func cancelScan() {
        scanTask?.cancel()
        scanTask = nil
        isScanning = false
    }

    func selectAll() {
        selectedItemIDs = Set(report?.items.map(\.id) ?? [])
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
        let selection = selectedItems
        let result = await trashService.trash(selection.map { ($0.url, $0.sizeBytes) })
        let moved = Set(result.movedURLs.map(\.standardizedFileURL.path))
        if var current = report {
            current = CleanupReport(
                items: current.items.filter { !moved.contains($0.id) },
                scannedAt: current.scannedAt
            )
            report = current
        }
        selectedItemIDs.subtract(moved)
        lastResultMessage = "\(Format.bytes(result.movedBytes)) in den Papierkorb bewegt. Speicher wird erst nach dem Leeren frei."
        if !result.errors.isEmpty {
            errorMessage = result.errors.joined(separator: "\n")
        }
        isTrashing = false
    }
}
