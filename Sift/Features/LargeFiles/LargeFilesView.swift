import AppKit
import SwiftUI

enum LargeFileScope: String, CaseIterable, Identifiable {
    case largeOrOld
    case small
    case all
    case folders

    var id: String { rawValue }

    var title: String {
        switch self {
        case .largeOrOld: "Groß & alt"
        case .small: "Kleine Dateien"
        case .all: "Alle Dateien"
        case .folders: "Ordner"
        }
    }
}

enum FileSortOrder: String, CaseIterable, Identifiable {
    case sizeDescending
    case sizeAscending
    case name
    case newest
    case oldest

    var id: String { rawValue }

    var title: String {
        switch self {
        case .sizeDescending: "Größe (absteigend)"
        case .sizeAscending: "Größe (aufsteigend)"
        case .name: "Name"
        case .newest: "Neueste zuerst"
        case .oldest: "Älteste zuerst"
        }
    }
}

struct FileTypeSummary: Identifiable {
    let type: FileTypeCategory
    let count: Int
    let bytes: Int64

    var id: String { type.id }
}

struct FileFolderSummary: Identifiable {
    let name: String
    let count: Int
    let bytes: Int64

    var id: String { name }
}

@MainActor
final class LargeFilesViewModel: ObservableObject {
    @Published var rootURL: URL?
    @Published var scope: LargeFileScope = .largeOrOld {
        didSet { if oldValue != scope { clearResults() } }
    }
    @Published var minimumMegabytes = 100.0
    @Published var smallMaximumMegabytes = 10.0
    @Published var unusedYears = 2.0
    @Published var searchText = "" {
        didSet { applyFiltersIfNeeded() }
    }
    @Published var sizeFilter: FileSizeFilter = .all {
        didSet { applyFiltersIfNeeded() }
    }
    @Published var ageFilter: FileAgeFilter = .all {
        didSet { applyFiltersIfNeeded() }
    }
    @Published var selectedTypes: Set<FileTypeCategory> = Set(FileTypeCategory.allCases) {
        didSet { applyFiltersIfNeeded() }
    }
    @Published var sortOrder: FileSortOrder = .sizeDescending {
        didSet { applyFiltersIfNeeded() }
    }
    @Published private(set) var allFiles: [FileEntry] = []
    @Published private(set) var visibleFiles: [FileEntry] = []
    @Published private(set) var typeSummaries: [FileTypeSummary] = []
    @Published private(set) var folderSummaries: [FileFolderSummary] = []
    @Published private(set) var selectedFolder: String?
    @Published private(set) var wasTruncated = false
    @Published var selectedIDs: Set<String> = []
    @Published private(set) var hasScanned = false
    @Published private(set) var isScanning = false
    @Published private(set) var isTrashing = false
    @Published private(set) var scanActivity = ""
    @Published private(set) var scanStartedAt: Date?
    @Published private(set) var lastScanAt: Date?
    @Published private(set) var trashCompleted = 0
    @Published private(set) var trashTotal = 0
    @Published var message: String?

    private var typesByID: [String: FileTypeCategory] = [:]
    private var foldersByID: [String: String] = [:]
    private var sizesByID: [String: Int64] = [:]
    private let scanner = LargeFileScanner()
    private let trash = TrashService()
    private var task: Task<Void, Never>?
    private var activeScanID: UUID?
    private var suppressFilterUpdates = false

    var selectedBytes: Int64 {
        selectedIDs.reduce(0) { $0 + (sizesByID[$1] ?? 0) }
    }

    var selectedCount: Int { selectedIDs.count }

    var scannedBytes: Int64 {
        allFiles.reduce(0) { $0 + $1.sizeBytes }
    }

    var hasActiveFilters: Bool {
        !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || sizeFilter != .all
            || ageFilter != .all
            || selectedTypes.count != FileTypeCategory.allCases.count
            || selectedFolder != nil
    }

    func type(for file: FileEntry) -> FileTypeCategory {
        typesByID[file.id] ?? .other
    }

    func prepareFolder(_ url: URL, scope: LargeFileScope = .all) {
        guard FileSafety.canScanFolder(url) else { return }
        rootURL = url
        self.scope = scope
        clearResults()
    }

    func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.prompt = "Auswählen"
        panel.directoryURL = rootURL ?? FileManager.default.homeDirectoryForCurrentUser
        guard panel.runModal() == .OK, let url = panel.url else { return }
        guard FileSafety.canScanFolder(url) else {
            message = FileSafety.scanFolderErrorMessage(for: url)
            return
        }
        rootURL = url
        clearResults()
    }

    func scan() {
        guard let root = rootURL, !isScanning else { return }
        isScanning = true
        message = nil
        scanActivity = "Ordner wird gelesen …"
        scanStartedAt = Date()
        let scanID = UUID()
        activeScanID = scanID
        let scanScope = scope

        var criteria = LargeFileCriteria()
        switch scope {
        case .largeOrOld:
            criteria.minimumBytes = Int64(minimumMegabytes * 1_000_000)
            criteria.maximumBytes = nil
            criteria.unusedInterval = unusedYears * 365 * 24 * 60 * 60
            criteria.includesOldSmallFiles = true
        case .small:
            criteria.minimumBytes = 0
            criteria.maximumBytes = Int64(smallMaximumMegabytes * 1_000_000)
            criteria.unusedInterval = 0
            criteria.includesOldSmallFiles = false
        case .all, .folders:
            criteria.minimumBytes = 0
            criteria.maximumBytes = nil
            criteria.unusedInterval = 0
            criteria.includesOldSmallFiles = false
        }

        task = Task {
            do {
                if scanScope == .folders {
                    let result = try await scanner.scanFolders(
                        root: root,
                        onProgress: { [weak self] count in
                            Task { @MainActor [weak self] in
                                guard let self, self.isScanning, self.activeScanID == scanID else { return }
                                self.scanActivity = "\(count.formatted()) Ordner gemessen …"
                            }
                        }
                    )
                    guard !Task.isCancelled, activeScanID == scanID else { return }
                    allFiles = result.folders
                    wasTruncated = result.wasTruncated
                    hasScanned = true
                    lastScanAt = Date()
                    selectedIDs = []
                    selectedTypes = Set(FileTypeCategory.allCases)
                    selectedFolder = nil
                    foldersByID = [:]
                    typeSummaries = []
                    folderSummaries = []
                    typesByID = [:]
                    sizesByID = Dictionary(uniqueKeysWithValues: result.folders.map { ($0.id, $0.sizeBytes) })
                    applyFilters()
                } else {
                    let result = try await scanner.scan(
                        root: root,
                        criteria: criteria,
                        onProgress: { [weak self] count in
                            Task { @MainActor [weak self] in
                                guard let self, self.isScanning, self.activeScanID == scanID else { return }
                                self.scanActivity = "\(count.formatted()) Dateien gelesen …"
                            }
                        }
                    )
                    guard !Task.isCancelled, activeScanID == scanID else { return }
                    allFiles = result.files
                    wasTruncated = result.wasTruncated
                    hasScanned = true
                    lastScanAt = Date()
                    selectedIDs = []
                    rebuildSummaries()
                    applyFilters()
                }
            } catch {
                if !(error is CancellationError) { message = error.localizedDescription }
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

    func toggleType(_ type: FileTypeCategory) {
        if selectedTypes.contains(type) {
            selectedTypes.remove(type)
        } else {
            selectedTypes.insert(type)
        }
    }

    func selectAllTypes() {
        selectedTypes = Set(FileTypeCategory.allCases)
    }

    func toggleFolder(_ folder: String) {
        selectedFolder = selectedFolder == folder ? nil : folder
        rebuildSummaries()
        applyFilters()
    }

    func showAllFolders() {
        guard selectedFolder != nil else { return }
        selectedFolder = nil
        rebuildSummaries()
        applyFilters()
    }

    func resetFilters() {
        suppressFilterUpdates = true
        searchText = ""
        sizeFilter = .all
        ageFilter = .all
        selectedTypes = Set(FileTypeCategory.allCases)
        selectedFolder = nil
        sortOrder = .sizeDescending
        suppressFilterUpdates = false
        rebuildSummaries()
        applyFilters()
    }

    func setSelected(_ id: String, selected: Bool) {
        if selected {
            selectedIDs.insert(id)
        } else {
            selectedIDs.remove(id)
        }
    }

    func selectAllVisible() {
        selectedIDs.formUnion(visibleFiles.map(\.id))
    }

    func clearSelection() {
        selectedIDs = []
    }

    func trashSelected() async {
        guard !selectedIDs.isEmpty, !isTrashing else { return }
        let selected = visibleFiles.filter { selectedIDs.contains($0.id) }
        guard !selected.isEmpty else { return }
        isTrashing = true
        trashCompleted = 0
        trashTotal = selected.count
        let result = await trash.trash(
            selected.map { ($0.url, $0.sizeBytes) },
            onProgress: { [weak self] done, total in
                Task { @MainActor [weak self] in
                    self?.trashCompleted = done
                    self?.trashTotal = total
                }
            }
        )
        let paths = Set(result.movedURLs.map(\.standardizedFileURL.path))
        allFiles.removeAll { paths.contains($0.id) }
        selectedIDs.subtract(paths)
        rebuildSummaries()
        applyFilters()
        message = "\(Format.bytes(result.movedBytes)) in den Papierkorb bewegt."
        if !result.errors.isEmpty { message = result.errors.joined(separator: "\n") }
        isTrashing = false
        trashCompleted = 0
        trashTotal = 0
    }

    private func clearResults() {
        allFiles = []
        visibleFiles = []
        typeSummaries = []
        folderSummaries = []
        typesByID = [:]
        foldersByID = [:]
        sizesByID = [:]
        selectedFolder = nil
        wasTruncated = false
        hasScanned = false
        lastScanAt = nil
        selectedIDs = []
    }

    private func rebuildSummaries() {
        guard let root = rootURL else {
            typesByID = [:]
            foldersByID = [:]
            sizesByID = [:]
            typeSummaries = []
            folderSummaries = []
            selectedFolder = nil
            return
        }

        foldersByID = Dictionary(uniqueKeysWithValues: allFiles.map {
            ($0.id, FileFolderName.topLevel(for: $0, root: root))
        })
        let groupedFolders = Dictionary(grouping: allFiles) {
            foldersByID[$0.id] ?? "Direkt im Ordner"
        }
        folderSummaries = groupedFolders.map { name, files in
            FileFolderSummary(
                name: name,
                count: files.count,
                bytes: files.reduce(0) { $0 + $1.sizeBytes }
            )
        }.sorted { $0.bytes > $1.bytes }

        if let selectedFolder, !folderSummaries.contains(where: { $0.name == selectedFolder }) {
            self.selectedFolder = nil
        }

        sizesByID = Dictionary(uniqueKeysWithValues: allFiles.map { ($0.id, $0.sizeBytes) })
        typesByID = Dictionary(uniqueKeysWithValues: allFiles.map {
            ($0.id, FileTypeCategory.category(for: $0.url))
        })
        let source: [FileEntry]
        if let selectedFolder {
            source = allFiles.filter { foldersByID[$0.id] == selectedFolder }
        } else {
            source = allFiles
        }
        let groupedTypes = Dictionary(grouping: source) { typesByID[$0.id] ?? .other }
        typeSummaries = groupedTypes.map { type, files in
            FileTypeSummary(
                type: type,
                count: files.count,
                bytes: files.reduce(0) { $0 + $1.sizeBytes }
            )
        }.sorted { $0.bytes > $1.bytes }
    }

    private func applyFiltersIfNeeded() {
        guard !suppressFilterUpdates else { return }
        applyFilters()
    }

    private func applyFilters() {
        guard hasScanned else {
            visibleFiles = []
            return
        }
        let filter = FileResultFilter(
            types: selectedTypes,
            searchText: searchText,
            size: sizeFilter,
            age: ageFilter,
            folder: selectedFolder
        )
        let filtered = filter.apply(to: allFiles, typesByID: typesByID, foldersByID: foldersByID)
        visibleFiles = sort(filtered)
        selectedIDs.formIntersection(Set(visibleFiles.map(\.id)))
    }

    private func sort(_ files: [FileEntry]) -> [FileEntry] {
        Self.sorted(files, by: sortOrder)
    }

    nonisolated static func sorted(_ files: [FileEntry], by order: FileSortOrder) -> [FileEntry] {
        switch order {
        case .sizeDescending:
            return files.sorted { $0.sizeBytes > $1.sizeBytes }
        case .sizeAscending:
            return files.sorted { $0.sizeBytes < $1.sizeBytes }
        case .name:
            return files.sorted {
                $0.name.localizedStandardCompare($1.name) == .orderedAscending
            }
        case .newest:
            return files.sorted { $0.modifiedAt > $1.modifiedAt }
        case .oldest:
            return files.sorted { $0.modifiedAt < $1.modifiedAt }
        }
    }
}

struct LargeFilesView: View {
    @ObservedObject var model: LargeFilesViewModel
    @State private var confirm = false

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                PageHeader(
                    title: "Groß & alt",
                    subtitle: "Große, kleine, alte oder alle Dateien und Ordner nach Größe, Typ, Alter und Name prüfen. Nichts ist vorausgewählt.",
                    symbol: "externaldrive"
                )

                scanCard

                if model.isScanning {
                    ScanActivityBanner(
                        title: model.scanActivity,
                        detail: model.rootURL.map { "Ordner: \($0.lastPathComponent)" } ?? "Dateigrößen, Typen und Zugriffsdaten werden gelesen.",
                        startedAt: model.scanStartedAt
                    )
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }

                if model.hasScanned {
                    filterCard
                    if model.folderSummaries.count > 1 {
                        folderBreakdown
                    }
                    if !model.typeSummaries.isEmpty {
                        typeBreakdown
                    }
                    resultsSection
                } else if !model.isScanning {
                    Card {
                        EmptyState(
                            symbol: "folder",
                            title: "Gezielt statt pauschal",
                            message: "Wähle beispielsweise Downloads, Dokumente oder einen Projektordner. Paketinhalte und versteckte Systemdateien werden übersprungen."
                        )
                    }
                }

                if let message = model.message { InlineMessage(text: message) }
            }
            .pagePadding()
            .animation(.easeInOut(duration: 0.2), value: model.isScanning)
        }
        .background(Theme.background)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if model.hasScanned {
                SelectionActionBar(
                    count: model.selectedCount,
                    bytes: model.selectedBytes,
                    detail: model.isTrashing
                        ? "\(model.trashCompleted) von \(model.trashTotal) bewegt …"
                        : (model.selectedCount == 0 ? "Alle auswählen markiert die aktuell gefilterten \(resultNoun)." : nil),
                    isBusy: model.isTrashing,
                    actionTitle: "In den Papierkorb",
                    onClear: { model.clearSelection() }
                ) {
                    confirm = true
                }
            }
        }
        .alert("Objekte in den Papierkorb bewegen?", isPresented: $confirm) {
            Button("Abbrechen", role: .cancel) {}
            Button("\(Format.bytes(model.selectedBytes)) bewegen") { Task { await model.trashSelected() } }
        } message: {
            Text("\(model.selectedCount) Objekte · \(Format.bytes(model.selectedBytes)) werden in den Papierkorb bewegt. Du kannst sie dort wiederherstellen.")
        }
    }

    private var scanCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 12) {
                    Button(model.rootURL == nil ? "Ordner auswählen" : "Ordner ändern", action: model.chooseFolder)
                        .buttonStyle(SecondaryButtonStyle())
                        .disabled(model.isScanning || model.isTrashing)
                    if let root = model.rootURL {
                        Label(root.path, systemImage: "folder")
                            .font(Typo.caption)
                            .foregroundStyle(Theme.secondaryInk)
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .layoutPriority(1)
                    } else {
                        Text("Wähle einen Ordner für einen gezielten Scan.")
                            .font(Typo.caption)
                            .foregroundStyle(Theme.tertiaryInk)
                    }
                    Spacer(minLength: 8)
                    Button("Durchsuchen", action: model.scan)
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(model.rootURL == nil || model.isScanning || model.isTrashing)
                    if model.isScanning {
                        Button("Abbrechen", action: model.cancel)
                            .buttonStyle(SecondaryButtonStyle())
                    }
                }

                Divider()

                HStack(spacing: 18) {
                    Text("Umfang").font(Typo.caption).foregroundStyle(Theme.secondaryInk)
                    Picker("Umfang", selection: $model.scope) {
                        ForEach(LargeFileScope.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(maxWidth: 340)
                    .disabled(model.isScanning || model.isTrashing)
                    Spacer(minLength: 0)
                }

                HStack(spacing: 24) {
                    switch model.scope {
                    case .largeOrOld:
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Groß ab \(Int(model.minimumMegabytes)) MB").font(Typo.footnote)
                            Slider(value: $model.minimumMegabytes, in: 25...2_000, step: 25)
                                .frame(minWidth: 150, idealWidth: 190, maxWidth: 220)
                        }
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Ungenutzt seit \(Int(model.unusedYears)) Jahren").font(Typo.footnote)
                            Slider(value: $model.unusedYears, in: 1...10, step: 1)
                                .frame(minWidth: 130, idealWidth: 170, maxWidth: 200)
                        }
                    case .small:
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Klein bis \(Int(model.smallMaximumMegabytes)) MB").font(Typo.footnote)
                            Slider(value: $model.smallMaximumMegabytes, in: 1...100, step: 1)
                                .frame(minWidth: 170, idealWidth: 230, maxWidth: 280)
                        }
                        Text("Alle Dateien bis zu dieser Größe, unabhängig vom Alter.")
                            .font(Typo.caption)
                            .foregroundStyle(Theme.secondaryInk)
                            .fixedSize(horizontal: false, vertical: true)
                    case .all:
                        Text("Alle Dateien im Ordner. Der Scan ist auf \(LargeFileScanner.candidateLimit.formatted()) Treffer begrenzt; filtere danach nach Größe, Typ oder Alter.")
                            .font(Typo.caption)
                            .foregroundStyle(Theme.secondaryInk)
                            .fixedSize(horizontal: false, vertical: true)
                    case .folders:
                        Text("Listet die unmittelbaren Unterordner mit ihrer belegten Größe. So lässt sich ein großer Ordner wie ein Simulator- oder Projektordner als Ganzes prüfen und in den Papierkorb bewegen.")
                            .font(Typo.caption)
                            .foregroundStyle(Theme.secondaryInk)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
                .disabled(model.isScanning || model.isTrashing)

                if model.wasTruncated {
                    InlineMessage(
                        text: "Der Scan wurde nach \(LargeFileScanner.candidateLimit.formatted()) Treffern begrenzt. Wähle einen engeren Ordner für vollständige Ergebnisse.",
                        symbol: "exclamationmark.triangle"
                    )
                }
            }
        }
    }

    private var filterCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Ergebnisse filtern").font(Typo.title3)
                        Text("\(model.visibleFiles.count) von \(model.allFiles.count) \(resultNoun) · \(Format.bytes(model.scannedBytes))")
                            .font(Typo.footnote)
                            .monospacedDigit()
                            .foregroundStyle(Theme.secondaryInk)
                    }
                    Spacer(minLength: 12)
                    Button("Zurücksetzen") { model.resetFilters() }
                        .buttonStyle(.plain)
                        .font(Typo.caption)
                        .foregroundStyle(model.hasActiveFilters ? Theme.accent : Theme.tertiaryInk)
                        .disabled(!model.hasActiveFilters)
                }

                HStack(spacing: 7) {
                    Image(systemName: "magnifyingglass").foregroundStyle(Theme.secondaryInk)
                    TextField("Dateiname filtern", text: $model.searchText)
                        .textFieldStyle(.roundedBorder)
                        .frame(maxWidth: 320)
                        .accessibilityLabel("Dateiname filtern")
                    Spacer(minLength: 0)
                }

                HStack(spacing: 18) {
                    HStack(spacing: 6) {
                        Text("Größe").font(Typo.caption).foregroundStyle(Theme.secondaryInk)
                        Picker("Größe", selection: $model.sizeFilter) {
                            ForEach(FileSizeFilter.allCases) { Text($0.title).tag($0) }
                        }
                        .labelsHidden()
                        .frame(width: 175)
                    }
                    HStack(spacing: 6) {
                        Text("Alter").font(Typo.caption).foregroundStyle(Theme.secondaryInk)
                        Picker("Alter", selection: $model.ageFilter) {
                            ForEach(FileAgeFilter.allCases) { Text($0.title).tag($0) }
                        }
                        .labelsHidden()
                        .frame(width: 175)
                    }
                    HStack(spacing: 6) {
                        Text("Sortierung").font(Typo.caption).foregroundStyle(Theme.secondaryInk)
                        Picker("Sortierung", selection: $model.sortOrder) {
                            ForEach(FileSortOrder.allCases) { Text($0.title).tag($0) }
                        }
                        .labelsHidden()
                        .frame(width: 185)
                    }
                    Spacer(minLength: 0)
                }

                if model.selectedTypes.isEmpty {
                    InlineMessage(
                        text: "Wähle unten mindestens einen Dateityp, um Ergebnisse zu sehen.",
                        symbol: "line.3.horizontal.decrease.circle"
                    )
                }
            }
        }
    }

    private var folderBreakdown: some View {
        Card(padding: 0) {
            VStack(spacing: 0) {
                HStack {
                    Text("Nach Ordner").font(Typo.title3)
                    if let folder = model.selectedFolder {
                        Text("· \(folder)")
                            .font(Typo.caption)
                            .foregroundStyle(Theme.accent)
                            .lineLimit(1)
                    }
                    Spacer()
                    Button("Alle Ordner") { model.showAllFolders() }
                        .buttonStyle(.plain)
                        .font(Typo.caption)
                        .foregroundStyle(model.selectedFolder == nil ? Theme.tertiaryInk : Theme.accent)
                        .disabled(model.selectedFolder == nil)
                }
                .padding(18)

                ForEach(model.folderSummaries) { summary in
                    Button {
                        model.toggleFolder(summary.name)
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "folder")
                                .foregroundStyle(Theme.accent)
                                .frame(width: 24)
                            Text(summary.name)
                                .foregroundStyle(Theme.ink)
                                .lineLimit(1)
                                .truncationMode(.middle)
                            Spacer()
                            Text("\(summary.count.formatted()) Dateien · \(Format.bytes(summary.bytes))")
                                .font(Typo.caption)
                                .foregroundStyle(Theme.secondaryInk)
                                .monospacedDigit()
                            Image(systemName: model.selectedFolder == summary.name ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(model.selectedFolder == summary.name ? Theme.accent : Theme.tertiaryInk)
                        }
                        .padding(.horizontal, 18)
                        .padding(.vertical, 11)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(summary.name), \(summary.count) Dateien, \(Format.bytes(summary.bytes))")

                    if summary.id != model.folderSummaries.last?.id {
                        Divider().padding(.leading, 54)
                    }
                }
            }
        }
    }

    private var typeBreakdown: some View {
        Card(padding: 0) {
            VStack(spacing: 0) {
                HStack {
                    Text("Nach Dateityp").font(Typo.title3)
                    if let folder = model.selectedFolder {
                        Text("· \(folder)")
                            .font(Typo.caption)
                            .foregroundStyle(Theme.secondaryInk)
                            .lineLimit(1)
                    }
                    Spacer()
                    Button("Alle Typen") { model.selectAllTypes() }
                        .buttonStyle(.plain)
                        .font(Typo.caption)
                        .foregroundStyle(model.selectedTypes.count == FileTypeCategory.allCases.count ? Theme.tertiaryInk : Theme.accent)
                        .disabled(model.selectedTypes.count == FileTypeCategory.allCases.count)
                }
                .padding(18)

                ForEach(model.typeSummaries) { summary in
                    Button {
                        model.toggleType(summary.type)
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: summary.type.symbol)
                                .foregroundStyle(Theme.accent)
                                .frame(width: 24)
                            Text(summary.type.title).foregroundStyle(Theme.ink)
                            Spacer()
                            Text("\(summary.count.formatted()) Dateien · \(Format.bytes(summary.bytes))")
                                .font(Typo.caption)
                                .foregroundStyle(Theme.secondaryInk)
                                .monospacedDigit()
                            Image(systemName: model.selectedTypes.contains(summary.type) ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(model.selectedTypes.contains(summary.type) ? Theme.accent : Theme.tertiaryInk)
                        }
                        .padding(.horizontal, 18)
                        .padding(.vertical, 11)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(summary.type.title), \(summary.count) Dateien, \(Format.bytes(summary.bytes))")

                    if summary.id != model.typeSummaries.last?.id {
                        Divider().padding(.leading, 54)
                    }
                }
            }
        }
    }

    private var resultsSection: some View {
        VStack(spacing: 16) {
            HStack(spacing: 10) {
                SectionHeader(
                    title: "Ergebnisse",
                    detail: model.visibleFiles.count == model.allFiles.count
                        ? "\(model.allFiles.count) \(resultNoun)"
                        : "\(model.visibleFiles.count) von \(model.allFiles.count) \(resultNoun)"
                )
                Spacer(minLength: 12)
                Button("Alle auswählen") { model.selectAllVisible() }
                    .disabled(model.visibleFiles.isEmpty || model.isTrashing)
                    .accessibilityHint("Wählt alle aktuell gefilterten \(resultNoun) aus")
                Button("Auswahl aufheben", action: model.clearSelection)
                    .disabled(model.selectedIDs.isEmpty || model.isTrashing)
            }

            if model.allFiles.isEmpty {
                Card {
                    EmptyState(
                        symbol: "checkmark.circle",
                        title: "Keine Treffer",
                        message: "Mit diesen Grenzwerten gibt es hier nichts anzuzeigen."
                    )
                }
            } else if model.visibleFiles.isEmpty {
                Card {
                    EmptyState(
                        symbol: "line.3.horizontal.decrease.circle",
                        title: "Keine \(resultNoun) für diese Filter",
                        message: "Passe Größe, Alter oder den Namen an."
                    )
                }
            } else {
                Card(padding: 0) {
                    LazyVStack(spacing: 0) {
                        ForEach(model.visibleFiles) { file in
                            HStack(spacing: 14) {
                                Toggle("", isOn: binding(for: file))
                                    .toggleStyle(.checkbox)
                                    .labelsHidden()
                                    .accessibilityLabel("\(file.name) auswählen")
                                Image(systemName: file.isDirectory ? "folder" : model.type(for: file).symbol)
                                    .foregroundStyle(Theme.accent)
                                    .frame(width: 26)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(file.name).foregroundStyle(Theme.ink).lineLimit(1)
                                    Text(file.url.deletingLastPathComponent().path)
                                        .font(Typo.caption2)
                                        .foregroundStyle(Theme.tertiaryInk)
                                        .lineLimit(1)
                                        .truncationMode(.middle)
                                    Text(detail(for: file))
                                        .font(Typo.caption2)
                                        .foregroundStyle(Theme.secondaryInk)
                                }
                                Spacer()
                                Text(Format.bytes(file.sizeBytes)).font(Typo.headline).monospacedDigit()
                            }
                            .padding(16)
                            if file.id != model.visibleFiles.last?.id {
                                Divider().padding(.leading, 54)
                            }
                        }
                    }
                }
            }
        }
    }

    private var resultNoun: String {
        model.scope == .folders ? "Ordner" : "Dateien"
    }

    private func detail(for file: FileEntry) -> String {
        var parts = [file.isDirectory ? "Ordner" : model.type(for: file).title]
        if let accessed = file.accessedAt {
            parts.append("Zuletzt geöffnet: \(Format.date(accessed))")
        }
        return parts.joined(separator: " · ")
    }

    private func binding(for file: FileEntry) -> Binding<Bool> {
        Binding(
            get: { model.selectedIDs.contains(file.id) },
            set: { model.setSelected(file.id, selected: $0) }
        )
    }
}
