import AppKit
import SwiftUI

@main
struct SiftApp: App {
    @StateObject private var model = AppModel()

    init() {
        Typo.registerFont()
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("-siftLight") {
            NSApplication.shared.appearance = NSAppearance(named: .aqua)
        } else if arguments.contains("-siftDark") {
            NSApplication.shared.appearance = NSAppearance(named: .darkAqua)
        }
        #endif
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(model)
                .font(Typo.body)
                .tint(Theme.accent)
                .frame(minWidth: 980, minHeight: 680)
                .background(Theme.background)
        }
        .defaultSize(width: 1220, height: 820)
        .windowToolbarStyle(.unified)
        .commands {
            CommandGroup(after: .sidebar) {
                Button("Speicher aktualisieren") {
                    model.refreshStorage()
                }
                .keyboardShortcut("r", modifiers: [.command])
            }
        }
    }
}
