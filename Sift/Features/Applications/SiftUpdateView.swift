import AppKit
import SwiftUI

enum SiftUpdateState: Equatable {
    case idle
    case upToDate(latest: String)
    case available(SiftRelease)

    var hasChecked: Bool { self != .idle }

    var release: SiftRelease? {
        if case .available(let release) = self { return release }
        return nil
    }
}

@MainActor
final class SiftUpdateViewModel: ObservableObject {
    @Published private(set) var state: SiftUpdateState = .idle
    @Published private(set) var isChecking = false
    @Published private(set) var message: String?

    private let service: SiftUpdateService
    private var task: Task<Void, Never>?

    init(service: SiftUpdateService = SiftUpdateService()) {
        self.service = service
    }

    func check() {
        guard !isChecking else { return }
        isChecking = true
        message = nil
        let currentVersion = AppVersion.current

        task = Task {
            defer {
                isChecking = false
                task = nil
            }
            do {
                let result = try await service.check(currentVersion: currentVersion)
                guard !Task.isCancelled else { return }
                switch result {
                case .upToDate(_, let latest):
                    state = .upToDate(latest: latest)
                case .available(_, let release):
                    state = .available(release)
                }
            } catch is CancellationError {
                // Keep the last result when the owner cancels.
            } catch let error as URLError where error.code == .cancelled {
                // Keep the last result when the owner cancels.
            } catch {
                message = "Update-Prüfung nicht möglich: \(error.localizedDescription)"
            }
        }
    }

    func cancel() {
        task?.cancel()
    }

    func open(_ release: SiftRelease) {
        NSWorkspace.shared.open(release.pageURL)
    }
}

struct SiftUpdateCard: View {
    @StateObject private var model = SiftUpdateViewModel()

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .top, spacing: 18) {
                    Image(systemName: "arrow.down.circle")
                        .font(Typo.title)
                        .foregroundStyle(Theme.accent)
                        .frame(width: 28)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 5) {
                        Text("Sift-Update")
                            .font(Typo.title3)
                            .foregroundStyle(Theme.ink)
                        Text("Version \(AppVersion.current) (Build \(AppVersion.build))")
                            .font(Typo.caption)
                            .foregroundStyle(Theme.secondaryInk)
                            .monospacedDigit()
                    }
                    Spacer(minLength: 0)
                }

                Text(statusText)
                    .font(Typo.subheadline)
                    .foregroundStyle(isAvailable ? Theme.accent : Theme.secondaryInk)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 12) {
                    Button(model.isChecking ? "Prüfe…" : (model.state.hasChecked ? "Erneut prüfen" : "Nach Sift-Updates suchen")) {
                        model.check()
                    }
                    .buttonStyle(SecondaryButtonStyle())
                    .disabled(model.isChecking)

                    if model.isChecking {
                        Button("Abbrechen") { model.cancel() }
                            .buttonStyle(SecondaryButtonStyle())
                        ProgressView()
                            .controlSize(.small)
                    }

                    Spacer(minLength: 0)
                }

                if let release = model.state.release {
                    Button("Release öffnen") { model.open(release) }
                        .buttonStyle(PrimaryButtonStyle())
                }

                if let message = model.message {
                    InlineMessage(text: message, symbol: "exclamationmark.triangle")
                }

                Text("Prüft nur auf Knopfdruck die öffentliche GitHub-Release-Liste. Keine automatische Suche, kein Konto, kein API-Schlüssel.")
                    .font(Typo.caption)
                    .foregroundStyle(Theme.secondaryInk)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var statusText: String {
        if model.isChecking {
            return "GitHub wird nach der neuesten Version gefragt…"
        }
        switch model.state {
        case .idle:
            return "Bereit für die manuelle Prüfung."
        case .upToDate:
            return "Sift \(AppVersion.current) ist aktuell."
        case .available(let release):
            return "Version \(release.version)\(release.isPrerelease ? " (Vorabversion)" : "") ist verfügbar."
        }
    }

    private var isAvailable: Bool {
        model.state.release != nil
    }
}
