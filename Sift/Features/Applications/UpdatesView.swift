import AppKit
import SwiftUI

@MainActor
final class UpdatesViewModel: ObservableObject {
    @Published private(set) var updates: [AppUpdate] = []
    @Published private(set) var storeAppCount = 0
    @Published private(set) var checkedCount = 0
    @Published private(set) var isChecking = false
    @Published private(set) var hasChecked = false
    @Published var message: String?

    private let applications = ApplicationService()
    private let updater = AppUpdateService()
    private var task: Task<Void, Never>?

    func check() {
        guard !isChecking else { return }
        isChecking = true
        message = nil
        task = Task {
            do {
                let apps = try await applications.installedApplications()
                storeAppCount = apps.count { $0.hasAppStoreReceipt }
                checkedCount = apps.count
                let available = try await updater.check(for: apps)
                guard !Task.isCancelled else { return }
                updates = available
                hasChecked = true
            } catch is CancellationError {
            } catch {
                message = "Update-Prüfung nicht möglich: \(error.localizedDescription)"
            }
            isChecking = false
        }
    }

    func cancel() {
        task?.cancel()
        isChecking = false
    }

    func open(_ update: AppUpdate) {
        guard let url = update.storeURL else { return }
        NSWorkspace.shared.open(url)
    }
}

struct UpdatesView: View {
    @StateObject private var model = UpdatesViewModel()

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                PageHeader(title: "Programm-Updates", subtitle: "Sift selbst und App-Store-Programme prüfen — nur auf ausdrücklichen Wunsch.", symbol: "arrow.triangle.2.circlepath")
                SiftUpdateCard()
                Card {
                    HStack(spacing: 18) {
                        Image(systemName: "lock.shield").font(Typo.title).foregroundStyle(Theme.accent)
                        VStack(alignment: .leading, spacing: 5) {
                            Text("Netzwerk nur auf Knopfdruck").font(Typo.headline)
                            Text("Beim Prüfen der App-Store-Programme werden Bundle-Kennungen an itunes.apple.com gesendet; die Sift-Prüfung fragt nur die öffentliche GitHub-Release-Liste ab. Keine Analyse, kein Konto, kein API-Schlüssel. Programme aus anderen Quellen bleiben unangetastet.")
                                .font(Typo.caption).foregroundStyle(Theme.secondaryInk).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                HStack {
                    Button(model.hasChecked ? "Erneut prüfen" : "Updates prüfen", action: model.check)
                        .buttonStyle(PrimaryButtonStyle()).disabled(model.isChecking)
                    if model.isChecking { Button("Abbrechen", action: model.cancel) }
                    if model.isChecking { ProgressView().controlSize(.small) }
                    Spacer()
                    if model.hasChecked {
                        Text("\(model.updates.count) Updates · \(model.storeAppCount) App-Store-Programme")
                            .font(Typo.footnote).monospacedDigit().foregroundStyle(Theme.secondaryInk)
                    }
                }
                if let message = model.message { InlineMessage(text: message, symbol: "exclamationmark.triangle") }
                if model.hasChecked {
                    if model.updates.isEmpty {
                        Card { EmptyState(symbol: "checkmark.circle", title: "Keine App-Store-Updates gemeldet", message: "Apples Katalog meldet für die geprüften Programme keine höheren Versionen. Andere Programmquellen wurden nicht geprüft.") }
                    } else {
                        Card(padding: 0) {
                            ForEach(model.updates) { update in
                                HStack(spacing: 14) {
                                    AppIconView(url: update.app.url)
                                    VStack(alignment: .leading) {
                                        Text(update.app.name).foregroundStyle(Theme.ink)
                                        Text("\(update.app.version) → \(update.availableVersion)").font(Typo.caption).foregroundStyle(Theme.accent).monospacedDigit()
                                    }
                                    Spacer()
                                    Button("Im App Store öffnen") { model.open(update) }.buttonStyle(SecondaryButtonStyle()).disabled(update.storeURL == nil)
                                }.padding(16)
                                if update.id != model.updates.last?.id { Divider().padding(.leading, 72) }
                            }
                        }
                    }
                } else if !model.isChecking {
                    Card { EmptyState(symbol: "arrow.down.app", title: "Updates bleiben deine Entscheidung", message: "Sift installiert nichts automatisch. Du öffnest jeden Treffer im App Store und bestätigst das Update dort.") }
                }
            }.pagePadding()
        }.background(Theme.background)
    }
}
