import AppKit
import Combine
import Foundation

@MainActor
final class DuplicatesViewModel: ObservableObject {
    @Published var rootURL: URL?
    @Published var mode: DuplicateMode = .exact
    @Published private(set) var result: DuplicateScanResult?
    @Published var selectedIDs: Set<String> = []
    @Published private(set) var isScanning = false
    @Published private(set) var isTrashing = false
    @Published var errorMessage: String?
    @Published var resultMessage: String?

    private var task: Task<Void, Never>?
    private let scanner = DuplicateScanner()
    private let trash = TrashService()

    var selectedBytes: Int64 {
        let files = result?.groups.flatMap(\.files) ?? []
        return files.filter { selectedIDs.contains($0.id) }.reduce(0) { $0 + $1.sizeBytes }
    }

    func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = "Auswählen"
        panel.message = "Wähle einen Projekt-, Bilder- oder Dokumentenordner."
        panel.directoryURL = rootURL ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Pictures")
        guard panel.runModal() == .OK else { return }
        rootURL = panel.url
        result = nil
        selectedIDs = []
    }

    func scan() {
        guard let rootURL, !isScanning else { return }
        isScanning = true
        errorMessage = nil
        resultMessage = nil
        let mode = mode
        task = Task {
            do {
                let result = try await scanner.scan(root: rootURL, mode: mode)
                guard !Task.isCancelled else { return }
                self.result = result
                selectedIDs = []
            } catch is CancellationError {
            } catch {
                errorMessage = error.localizedDescription
            }
            isScanning = false
        }
    }

    func cancel() {
        task?.cancel()
        isScanning = false
    }

    func selectSuggested() {
        selectedIDs = Set(result?.groups.flatMap(\.suggestedFileIDs) ?? [])
    }

    func trashSelected() async {
        let files = result?.groups.flatMap(\.files).filter { selectedIDs.contains($0.id) } ?? []
        guard !files.isEmpty else { return }
        isTrashing = true
        let moved = await trash.trash(files.map { ($0.url, $0.sizeBytes) })
        let paths = Set(moved.movedURLs.map(\.path))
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
    }
}
