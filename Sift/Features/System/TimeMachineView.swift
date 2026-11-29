import SwiftUI

@MainActor
final class TimeMachineViewModel: ObservableObject {
    @Published private(set) var snapshots: [TimeMachineSnapshot] = []
    @Published private(set) var hasLoaded = false
    @Published private(set) var isBusy = false
    @Published var amountGB = 10.0
    @Published var message: String?
    private let service = TimeMachineService()

    func load() {
        guard !isBusy else { return }
        isBusy = true
        Task {
            snapshots = await service.snapshots()
            hasLoaded = true
            isBusy = false
        }
    }

    func thin() {
        isBusy = true
        let bytes = Int64(amountGB * 1_000_000_000)
        Task {
            let result = await service.thin(bytes: bytes)
            message = result.succeeded ? "Ausdünnen abgeschlossen." : (result.output.isEmpty ? "Nicht ausgeführt. Administratorrechte sind erforderlich." : result.output)
            snapshots = await service.snapshots()
            isBusy = false
        }
    }

    func delete(_ snapshot: TimeMachineSnapshot) {
        isBusy = true
        Task {
            let result = await service.delete(snapshot)
            message = result.succeeded ? "Schnappschuss gelöscht." : (result.output.isEmpty ? "Nicht gelöscht." : result.output)
            snapshots = await service.snapshots()
            isBusy = false
        }
    }
}

struct TimeMachineView: View {
    @StateObject private var model = TimeMachineViewModel()
    @State private var confirmThin = false
    @State private var pendingSnapshot: TimeMachineSnapshot?

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                PageHeader(title: "Time Machine", subtitle: "Lokale APFS-Schnappschüsse anzeigen, gezielt löschen oder Speicher mit Apples tmutil freigeben.", symbol: "clock.arrow.2.circlepath")
                Card {
                    VStack(spacing: 16) {
                        HStack {
                            VStack(alignment: .leading) {
                                Text("Bis zu \(Int(model.amountGB)) GB ausdünnen").font(Typo.headline)
                                Text("tmutil mit Dringlichkeit 4. macOS entscheidet, welche Schnappschüsse entfernt werden.").font(Typo.caption).foregroundStyle(Theme.secondaryInk)
                            }
                            Spacer()
                            Button("Ausdünnen") { confirmThin = true }.buttonStyle(PrimaryButtonStyle()).disabled(model.isBusy)
                        }
                        Slider(value: $model.amountGB, in: 5...100, step: 5)
                    }
                }
                HStack {
                    SectionHeader(title: "Lokale Schnappschüsse", detail: "\(model.snapshots.count)")
                    Spacer()
                    if model.isBusy { ProgressView().controlSize(.small) }
                    Button("Neu laden", action: model.load).disabled(model.isBusy)
                }
                if model.snapshots.isEmpty && model.hasLoaded {
                    Card { EmptyState(symbol: "checkmark.circle", title: "Keine lokalen Schnappschüsse", message: "tmutil meldet derzeit keine lokalen Time-Machine-Schnappschüsse auf dem Systemvolume.") }
                } else {
                    Card(padding: 0) {
                        ForEach(model.snapshots) { snapshot in
                            HStack {
                                Image(systemName: "clock.arrow.circlepath").foregroundStyle(Theme.accent)
                                VStack(alignment: .leading) {
                                    Text(snapshot.date?.formatted(date: .long, time: .shortened) ?? snapshot.name).foregroundStyle(Theme.ink)
                                    Text(snapshot.name).font(Typo.caption2).foregroundStyle(Theme.tertiaryInk).textSelection(.enabled)
                                }
                                Spacer()
                                Button("Löschen") { pendingSnapshot = snapshot }.buttonStyle(SecondaryButtonStyle()).disabled(model.isBusy)
                            }.padding(16)
                            if snapshot.id != model.snapshots.last?.id { Divider().padding(.leading, 44) }
                        }
                    }
                }
                InlineMessage(text: "Diese Vorgänge benötigen Administratorrechte und wirken auf lokale Wiederherstellungspunkte. Deine externen Time-Machine-Backups werden nicht verändert.", symbol: "exclamationmark.triangle")
                if let message = model.message { InlineMessage(text: message) }
            }.pagePadding()
        }.background(Theme.background)
        .task { if !model.hasLoaded { model.load() } }
        .alert("Lokale Schnappschüsse ausdünnen?", isPresented: $confirmThin) {
            Button("Abbrechen", role: .cancel) {}
            Button("Mit Administratorrechten ausführen") { model.thin() }
        } message: { Text("macOS darf bis zu \(Int(model.amountGB)) GB an lokalen Schnappschüssen entfernen.") }
        .alert(item: $pendingSnapshot) { snapshot in
            Alert(
                title: Text("Schnappschuss löschen?"),
                message: Text(snapshot.name),
                primaryButton: .cancel(),
                secondaryButton: .destructive(Text("Löschen")) { model.delete(snapshot) }
            )
        }
    }
}
