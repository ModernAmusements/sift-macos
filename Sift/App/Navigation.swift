import SwiftUI

enum SidebarSection: String, CaseIterable, Identifiable {
    case dashboard
    case storage
    case cleanup
    case duplicates
    case largeFiles
    case documentVersions
    case applications
    case updates
    case performance
    case loginItems
    case maintenance
    case protection
    case timeMachine
    case visibility
    case customization
    case settings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .dashboard: "Übersicht"
        case .storage: "Speicherübersicht"
        case .cleanup: "Speicher bereinigen"
        case .duplicates: "Duplikate"
        case .largeFiles: "Groß & alt"
        case .documentVersions: "Dokumentversionen"
        case .applications: "Programme"
        case .updates: "Programm-Updates"
        case .performance: "Arbeitsspeicher"
        case .loginItems: "Anmeldeobjekte"
        case .maintenance: "Wartung"
        case .protection: "Schutz"
        case .timeMachine: "Time Machine"
        case .visibility: "Ordnersichtbarkeit"
        case .customization: "macOS anpassen"
        case .settings: "Einstellungen"
        }
    }

    var subtitle: String {
        switch self {
        case .dashboard: "Dein Mac auf einen Blick"
        case .storage: "Was belegt wie viel Platz"
        case .cleanup: "Caches, Logs und überflüssige Dateien"
        case .duplicates: "Exakte Kopien und ähnliche Bilder"
        case .largeFiles: "Speicherfresser und alte Dokumente"
        case .documentVersions: "Alte Versionen ausgewählter Dokumente"
        case .applications: "Programme und zugehörige Restdaten"
        case .updates: "App-Store-Programme aktuell halten"
        case .performance: "Speicherverbrauch verstehen und reduzieren"
        case .loginItems: "Benutzer-LaunchAgents kontrollieren"
        case .maintenance: "Native macOS-Wartungsskripte"
        case .protection: "Lokale Prüfung auf verdächtige Objekte"
        case .timeMachine: "Lokale Schnappschüsse ausdünnen"
        case .visibility: "Ausgewählte Ordner ein- oder ausblenden"
        case .customization: "Finder- und Dock-Einstellungen"
        case .settings: "Privatsphäre, Überwachung und Informationen"
        }
    }

    var symbol: String {
        switch self {
        case .dashboard: "square.grid.2x2"
        case .storage: "chart.pie"
        case .cleanup: "sparkles"
        case .duplicates: "square.on.square"
        case .largeFiles: "externaldrive"
        case .documentVersions: "clock.arrow.circlepath"
        case .applications: "square.stack.3d.up"
        case .updates: "arrow.triangle.2.circlepath"
        case .performance: "memorychip"
        case .loginItems: "person.crop.circle.badge.checkmark"
        case .maintenance: "wrench.and.screwdriver"
        case .protection: "shield.lefthalf.filled"
        case .timeMachine: "clock.arrow.2.circlepath"
        case .visibility: "eye"
        case .customization: "slider.horizontal.3"
        case .settings: "gearshape"
        }
    }

    static let cleanupGroup: [SidebarSection] = [.storage, .cleanup, .duplicates, .largeFiles, .documentVersions]
    static let applicationGroup: [SidebarSection] = [.applications, .updates]
    static let performanceGroup: [SidebarSection] = [.performance, .loginItems, .maintenance]
    static let systemGroup: [SidebarSection] = [.protection, .timeMachine, .visibility, .customization]
}

struct RootView: View {
    @EnvironmentObject private var model: AppModel
    @State private var selection: SidebarSection? = .dashboard

    var body: some View {
        NavigationSplitView {
            List(selection: $selection) {
                Section {
                    sidebarButton(.dashboard)
                }
                Section("Bereinigung") {
                    ForEach(SidebarSection.cleanupGroup) { sidebarButton($0) }
                }
                Section("Programme") {
                    ForEach(SidebarSection.applicationGroup) { sidebarButton($0) }
                }
                Section("Leistung") {
                    ForEach(SidebarSection.performanceGroup) { sidebarButton($0) }
                }
                Section("Schutz & System") {
                    ForEach(SidebarSection.systemGroup) { sidebarButton($0) }
                }
                Section {
                    sidebarButton(.settings)
                }
            }
            .listStyle(.sidebar)
            .scrollContentBackground(.hidden)
            .background(Theme.sidebar)
            .navigationSplitViewColumnWidth(min: 235, ideal: 255, max: 285)
            .safeAreaInset(edge: .top, spacing: 0) {
                HStack {
                    Image("SiftLockup")
                        .resizable()
                        .renderingMode(.template)
                        .aspectRatio(contentMode: .fit)
                        .frame(height: 25)
                        .foregroundStyle(Theme.ink)
                        .accessibilityLabel("Sift")
                    Spacer()
                }
                .padding(.horizontal, 22)
                .padding(.top, 18)
                .padding(.bottom, 12)
                .background(Theme.sidebar)
            }
        } detail: {
            ZStack {
                Theme.background.ignoresSafeArea()
                detailView
            }
            .navigationTitle(selection?.title ?? "Sift")
        }
        .background(Theme.background)
        .task {
            model.refreshStorage()
            model.protection.startMonitoringIfNeeded()
        }
    }

    private func sidebarButton(_ section: SidebarSection) -> some View {
        Label(section.title, systemImage: section.symbol)
            .font(Typo.subheadline)
            .tag(section)
            .accessibilityIdentifier("sidebar-\(section.rawValue)")
    }

    @ViewBuilder
    private var detailView: some View {
        switch selection ?? .dashboard {
        case .dashboard: DashboardView(selection: $selection)
        case .storage: StorageOverviewView(model: model.storageOverview, selection: $selection)
        case .cleanup: CleanupView(model: model.cleanup)
        case .duplicates: DuplicatesView(model: model.duplicates)
        case .largeFiles: LargeFilesView(model: model.largeFiles)
        case .documentVersions: DocumentVersionsView(model: model.documentVersions)
        case .applications: ApplicationsView()
        case .updates: UpdatesView()
        case .performance: PerformanceView()
        case .loginItems: LoginItemsView()
        case .maintenance: MaintenanceView()
        case .protection: ProtectionView(model: model.protection)
        case .timeMachine: TimeMachineView()
        case .visibility: FolderVisibilityView()
        case .customization: CustomizationView()
        case .settings: SettingsView()
        }
    }
}
