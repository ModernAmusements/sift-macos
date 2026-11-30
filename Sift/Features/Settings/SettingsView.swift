import AppKit
import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var appModel: AppModel

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                PageHeader(title: "Einstellungen", subtitle: "Datenschutz und Verhalten sind Teil des Produkts, nicht ein Kleingedrucktes.", symbol: "gearshape")
                Card {
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Überwachung").font(Typo.title3)
                        Toggle("Echtzeitüberwachung für Downloads und Startobjekte", isOn: Binding(
                            get: { appModel.protection.realTimeEnabled },
                            set: { appModel.protection.realTimeEnabled = $0 }
                        )).toggleStyle(.switch)
                        Toggle("Lokale Hintergrundprüfung alle 30 Minuten", isOn: Binding(
                            get: { appModel.protection.backgroundEnabled },
                            set: { appModel.protection.backgroundEnabled = $0 }
                        )).toggleStyle(.switch)
                        Text("Beide Prüfungen laufen nur, während Sift geöffnet ist. Es wird kein Hintergrunddienst installiert.")
                            .font(Typo.caption).foregroundStyle(Theme.secondaryInk)
                    }
                }
                Card {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("Datenschutz").font(Typo.title3)
                        privacyRow(symbol: "wifi.slash", title: "Standardmäßig offline", detail: "Scans und Bereinigung bleiben lokal. Nur die manuellen Updateprüfungen für Sift (GitHub) und App-Store-Programme (Apple) stellen eine HTTPS-Verbindung her.")
                        privacyRow(symbol: "person.crop.circle.badge.xmark", title: "Kein Konto und keine Analyse", detail: "Keine Werbung, kein Tracking, keine Telemetrie, keine Abos.")
                        privacyRow(symbol: "trash", title: "Papierkorb zuerst", detail: "Normale Bereinigung bewegt ausgewählte Objekte in den Papierkorb. Ausnahmen werden vorher ausdrücklich erklärt.")
                    }
                }
                Card {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Sift \(AppVersion.current) (Build \(AppVersion.build)) für macOS").font(Typo.title3)
                        Text("Native SwiftUI-App für macOS 14 und neuer. Direktverteilung mit Hardened Runtime; die vollständigen Systemwerkzeuge sind nicht für die App-Store-Sandbox ausgelegt.")
                            .font(Typo.subheadline).foregroundStyle(Theme.secondaryInk).fixedSize(horizontal: false, vertical: true)
                        HStack {
                            Link("modern-amusement.dev", destination: URL(string: "https://modern-amusement.dev")!)
                            Link("Impressum", destination: URL(string: "https://modern-amusement.dev/en/impressum")!)
                        }.font(Typo.caption)
                    }
                }
                MAByline()
            }.pagePadding()
        }.background(Theme.background)
    }

    private func privacyRow(symbol: String, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: symbol).foregroundStyle(Theme.accent).frame(width: 24)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(Typo.headline)
                Text(detail).font(Typo.caption).foregroundStyle(Theme.secondaryInk).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
