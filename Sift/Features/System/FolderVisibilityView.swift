import AppKit
import SwiftUI

struct VisibleFolder: Identifiable, Hashable {
    let url: URL
    let isHidden: Bool
    var id: String { url.path }
}

@MainActor
final class FolderVisibilityViewModel: ObservableObject {
    @Published private(set) var folders: [VisibleFolder] = []
    @Published var message: String?

    func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.showsHiddenFiles = true
        panel.prompt = "Auswählen"
        panel.message = "Wähle einen eigenen Ordner, dessen Sichtbarkeit du verwalten möchtest."
        guard panel.runModal() == .OK, let url = panel.url else { return }
        guard FileSafety.canTrash(url) else {
            message = "System- und Standardordner sind geschützt. Wähle einen Unterordner."
            return
        }
        let hidden = (try? url.resourceValues(forKeys: [.isHiddenKey]).isHidden) ?? false
        let folder = VisibleFolder(url: url, isHidden: hidden)
        folders.removeAll { $0.id == folder.id }
        folders.append(folder)
    }

    func setHidden(_ hidden: Bool, for folder: VisibleFolder) {
        do {
            var values = URLResourceValues()
            values.isHidden = hidden
            var url = folder.url
            try url.setResourceValues(values)
            guard let index = folders.firstIndex(of: folder) else { return }
            folders[index] = VisibleFolder(url: folder.url, isHidden: hidden)
            message = "\(folder.url.lastPathComponent) ist jetzt im Finder \(hidden ? "ausgeblendet" : "sichtbar")."
        } catch {
            message = error.localizedDescription
        }
    }

    func reveal(_ folder: VisibleFolder) {
        NSWorkspace.shared.activateFileViewerSelecting([folder.url])
    }
}

struct FolderVisibilityView: View {
    @StateObject private var model = FolderVisibilityViewModel()

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                PageHeader(title: "Ordnersichtbarkeit", subtitle: "Blende eigene Projektordner im Finder aus oder wieder ein. Der Inhalt wird nicht verschoben oder gelöscht.", symbol: "eye")
                HStack {
                    Button("Ordner hinzufügen", action: model.chooseFolder).buttonStyle(PrimaryButtonStyle())
                    Spacer()
                    Text("\(model.folders.count) verwaltete Ordner").font(Typo.caption).foregroundStyle(Theme.secondaryInk)
                }
                if model.folders.isEmpty {
                    Card { EmptyState(symbol: "folder.badge.plus", title: "Noch keine Ordner ausgewählt", message: "Sift ändert nur Ordner, die du hier einzeln auswählst. Home, Library, Downloads und Systemorte sind geschützt.") }
                } else {
                    Card(padding: 0) {
                        ForEach(model.folders) { folder in
                            HStack(spacing: 14) {
                                Image(systemName: folder.isHidden ? "eye.slash" : "eye").foregroundStyle(Theme.accent).frame(width: 28)
                                VStack(alignment: .leading) {
                                    Text(folder.url.lastPathComponent).foregroundStyle(Theme.ink)
                                    Text(folder.url.path).font(Typo.caption2).foregroundStyle(Theme.tertiaryInk).lineLimit(1).truncationMode(.middle)
                                }
                                Spacer()
                                Button("Im Finder zeigen") { model.reveal(folder) }.buttonStyle(SecondaryButtonStyle())
                                Button(folder.isHidden ? "Einblenden" : "Ausblenden") { model.setHidden(!folder.isHidden, for: folder) }.buttonStyle(SecondaryButtonStyle())
                            }.padding(16)
                            if folder.id != model.folders.last?.id { Divider().padding(.leading, 58) }
                        }
                    }
                }
                InlineMessage(text: "Ausgeblendete Ordner sind nicht verschlüsselt oder zugriffsgeschützt. Mit „Darstellung › Ausgeblendete Objekte einblenden“ im Finder kannst du sie jederzeit anzeigen.")
                if let message = model.message { InlineMessage(text: message) }
            }.pagePadding()
        }.background(Theme.background)
    }
}
