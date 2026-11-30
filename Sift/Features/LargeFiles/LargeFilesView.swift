import AppKit
import SwiftUI

enum LargeFileScope: String, CaseIterable, Identifiable {
    case largeOrOld
    case small
    case all

    var id: String { rawValue }

    var title: String {
        switch self {
        case .largeOrOld: "Groß & alt"
        case .small: "Kleine Dateien"
        case .all: "Alle Dateien"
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
        didSet { applyFilters() }
    }
    @Published var sizeFilter: FileSizeFilter = .all {
        didSet { applyFilters() }
    }
    @Published var ageFilter: FileAgeFilter = .all {
        didSet { applyFilters() }
    }
    @Published var selectedTypes: Set<FileTypeCategory> = Set(FileTypeCategory.allCases) {
        didSet { applyFilters() }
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
    @Published var message: String?

    private var typesByID: [String: FileTypeCategory] = [:]
    private var foldersByID: [String: String] = [:]
    private let scanner = LargeFileScanner()
    private let trash = TrashService()
    private var task: Task<Void, Never>?

    var selectedBytes: Int64 {
        visibleFiles.filter { selectedIDs.contains($0.id) }.reduce(0) { $0 + $1.sizeBytes }
    }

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

    func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.prompt = "Auswählen"
        panel.directoryURL = rootURL ?? FileManager.default.homeDirectoryForCurrentUser
        if panel.runModal() == .OK {
            rootURL = panel.url
            clearResults()
        }
    }

    func scan() {
        guard let root = rootURL, !isScanning else { return }
        isScanning = true
        message = nil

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
        case .all:
            criteria.minimumBytes = 0
            criteria.maximumBytes = nil
            criteria.unusedInterval = 0
            criteria.includesOldSmallFiles = false
        }

        task = Task {
            do {
                let result = try await scanner.scan(root: root, criteria: criteria)
                guard !Task.isCancelled else { return }
                allFiles = result.files
                wasTruncated = result.wasTruncated
                hasScanned = true
                selectedIDs = []
                rebuildSummaries()
                applyFilters()
            } catch {
                if !(error is CancellationError) { message = error.localizedDescription }
            }
            isScanning = false
        }
    }

    func cancel() {
        task?.cancel()
        isScanning = false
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
        searchText = ""
        sizeFilter = .all
        ageFilter = .all
        selectedTypes = Set(FileTypeCategory.allCases)
        selectedFolder = nil
        rebuildSummaries()
        applyFilters()
    }

    func trashSelected() async {
        let selected = visibleFiles.filter { selectedIDs.contains($0.id) }
        let result = await trash.trash(selected.map { ($0.url, $0.sizeBytes) })
        let paths = Set(result.movedURLs.map(\.path))
        allFiles.removeAll { paths.contains($0.id) }
        selectedIDs.subtract(paths)
        rebuildSummaries()
        applyFilters()
        message = "\(Format.bytes(result.movedBytes)) in den Papierkorb bewegt."
        if !result.errors.isEmpty { message = result.errors.joined(separator: "\n") }
    }

    private func clearResults() {
        allFiles = []
        visibleFiles = []
        typeSummaries = []
        folderSummaries = []
        typesByID = [:]
        foldersByID = [:]
        selectedFolder = nil
        wasTruncated = false
        hasScanned = false
        selectedIDs = []
    }

    private func rebuildSummaries() {
        guard let root = rootURL else {
            typesByID = [:]
            foldersByID = [:]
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
        visibleFiles = filter.apply(to: allFiles, typesByID: typesByID, foldersByID: foldersByID)
        selectedIDs.formIntersection(Set(visibleFiles.map(\.id)))
    }
}

struct LargeFilesView: View {
    @StateObject private var model = LargeFilesViewModel()
    @State private var confirm = false

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                PageHeader(
                    title: "Groß & alt",
                    subtitle: "Große, kleine, alte oder alle Dateien nach Größe, Typ, Alter und Name filtern. Keine Datei ist vorausgewählt.",
                    symbol: "externaldrive"
                )

                scanCard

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
        }
        .background(Theme.background)
        .alert("Dateien in den Papierkorb bewegen?", isPresented: $confirm) {
            Button("Abbrechen", role: .cancel) {}
            Button("\(Format.bytes(model.selectedBytes)) bewegen") { Task { await model.trashSelected() } }
        } message: { Text("Nur die ausgewählten Dateien werden bewegt.") }
    }

    private var scanCard: some View {
        Card {
            VStack(spacing: 18) {
                HStack(spacing: 12) {
                    Button(model.rootURL == nil ? "Ordner auswählen" : "Ordner ändern", action: model.chooseFolder)
                        .buttonStyle(SecondaryButtonStyle())
                    if let root = model.rootURL {
                        Text(root.path)
                            .font(Typo.caption)
                            .foregroundStyle(Theme.secondaryInk)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    Spacer(minLength: 12)
                    Picker("Umfang", selection: $model.scope) {
                        ForEach(LargeFileScope.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 330)
                    Button("Durchsuchen", action: model.scan)
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(model.rootURL == nil || model.isScanning)
                    if model.isScanning { Button("Abbrechen", action: model.cancel) }
                }

                HStack(spacing: 24) {
                    switch model.scope {
                    case .largeOrOld:
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Groß ab \(Int(model.minimumMegabytes)) MB").font(Typo.footnote)
                            Slider(value: $model.minimumMegabytes, in: 25...2_000, step: 25)
                                .frame(width: 190)
                        }
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Ungenutzt seit \(Int(model.unusedYears)) Jahren").font(Typo.footnote)
                            Slider(value: $model.unusedYears, in: 1...10, step: 1)
                                .frame(width: 170)
                        }
                    case .small:
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Klein bis \(Int(model.smallMaximumMegabytes)) MB").font(Typo.footnote)
                            Slider(value: $model.smallMaximumMegabytes, in: 1...100, step: 1)
                                .frame(width: 230)
                        }
                        Text("Alle Dateien bis zu dieser Größe, unabhängig vom Alter.")
                            .font(Typo.caption)
                            .foregroundStyle(Theme.secondaryInk)
                    case .all:
                        Text("Alle Dateien im Ordner. Der Scan ist auf \(LargeFileScanner.candidateLimit.formatted()) Treffer begrenzt; filtere danach nach Größe, Typ oder Alter.")
                            .font(Typo.caption)
                            .foregroundStyle(Theme.secondaryInk)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }

                if model.isScanning {
                    HStack(spacing: 10) {
                        ProgressView().controlSize(.small)
                        Text("Dateigrößen, Typen und Zugriffsdaten werden gelesen …")
                            .font(Typo.caption)
                            .foregroundStyle(Theme.secondaryInk)
                    }
                }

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
                HStack(alignment: .firstTextBaseline) {
                    Text("Ergebnisse filtern").font(Typo.title3)
                    Spacer()
                    Text("\(model.visibleFiles.count) von \(model.allFiles.count) Dateien · \(Format.bytes(model.scannedBytes))")
                        .font(Typo.footnote)
                        .monospacedDigit()
                        .foregroundStyle(Theme.secondaryInk)
                    Button("Zurücksetzen") { model.resetFilters() }
                        .buttonStyle(.plain)
                        .font(Typo.caption)
                        .foregroundStyle(model.hasActiveFilters ? Theme.accent : Theme.tertiaryInk)
                        .disabled(!model.hasActiveFilters)
                }

                HStack(spacing: 18) {
                    HStack(spacing: 7) {
                        Image(systemName: "magnifyingglass").foregroundStyle(Theme.secondaryInk)
                        TextField("Dateiname filtern", text: $model.searchText)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 200)
                            .accessibilityLabel("Dateiname filtern")
                    }
                    HStack(spacing: 6) {
                        Text("Größe").font(Typo.caption).foregroundStyle(Theme.secondaryInk)
                        Picker("Größe", selection: $model.sizeFilter) {
                            ForEach(FileSizeFilter.allCases) { Text($0.title).tag($0) }
                        }
                        .labelsHidden()
                        .frame(width: 165)
                    }
                    HStack(spacing: 6) {
                        Text("Alter").font(Typo.caption).foregroundStyle(Theme.secondaryInk)
                        Picker("Alter", selection: $model.ageFilter) {
                            ForEach(FileAgeFilter.allCases) { Text($0.title).tag($0) }
                        }
                        .labelsHidden()
                        .frame(width: 165)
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
            HStack {
                SectionHeader(
                    title: "Ergebnisse",
                    detail: model.visibleFiles.count == model.allFiles.count
                        ? "\(model.allFiles.count) Dateien"
                        : "\(model.visibleFiles.count) von \(model.allFiles.count) Dateien"
                )
                Spacer()
                Button("Auswahl aufheben") { model.selectedIDs = [] }
                    .disabled(model.selectedIDs.isEmpty)
                Button("In den Papierkorb") { confirm = true }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(model.selectedIDs.isEmpty)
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
                        title: "Keine Dateien für diese Filter",
                        message: "Passe Dateityp, Größe, Alter oder den Namen an."
                    )
                }
            } else {
                Card(padding: 0) {
                    LazyVStack(spacing: 0) {
                        ForEach(model.visibleFiles) { file in
                            HStack(spacing: 14) {
                                Toggle("", isOn: binding(for: file)).toggleStyle(.checkbox).labelsHidden()
                                Image(systemName: model.type(for: file).symbol)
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
                Text("Ausgewählt: \(model.visibleFiles.filter { model.selectedIDs.contains($0.id) }.count) Dateien · \(Format.bytes(model.selectedBytes))")
                    .font(Typo.footnote)
                    .monospacedDigit()
                    .foregroundStyle(Theme.secondaryInk)
            }
        }
    }

    private func detail(for file: FileEntry) -> String {
        var parts = [model.type(for: file).title]
        if let accessed = file.accessedAt {
            parts.append("Zuletzt geöffnet: \(Format.date(accessed))")
        }
        return parts.joined(separator: " · ")
    }

    private func binding(for file: FileEntry) -> Binding<Bool> {
        Binding(get: { model.selectedIDs.contains(file.id) }, set: { selected in
            if selected { model.selectedIDs.insert(file.id) } else { model.selectedIDs.remove(file.id) }
        })
    }
}
