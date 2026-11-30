import SwiftUI

struct ScanActivityBanner: View {
    let title: String
    var detail: String?
    var startedAt: Date?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var sweeping = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                ProgressView()
                    .controlSize(.small)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title.isEmpty ? "Scan läuft …" : title)
                        .font(Typo.headline)
                        .foregroundStyle(Theme.ink)
                    if let detail, !detail.isEmpty {
                        Text(detail)
                            .font(Typo.caption)
                            .foregroundStyle(Theme.secondaryInk)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                }
                Spacer(minLength: 12)
                if let startedAt {
                    ElapsedTimeView(startedAt: startedAt)
                }
            }

            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.fill)
                    if reduceMotion {
                        Capsule()
                            .fill(Theme.accent)
                            .frame(width: max(48, proxy.size.width * 0.24))
                    } else {
                        Capsule()
                            .fill(Theme.accent)
                            .frame(width: max(48, proxy.size.width * 0.24))
                            .offset(x: sweeping ? proxy.size.width : -proxy.size.width * 0.24)
                    }
                }
            }
            .frame(height: 4)
            .clipShape(Capsule())
        }
        .padding(18)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Theme.card)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Theme.separator.opacity(0.55), lineWidth: 1)
        )
        .onAppear { startSweep() }
        .onChange(of: reduceMotion) { _, shouldReduce in
            if shouldReduce {
                sweeping = false
            } else {
                startSweep()
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Scan läuft")
        .accessibilityValue(title)
    }

    private func startSweep() {
        guard !reduceMotion else { return }
        sweeping = false
        withAnimation(.linear(duration: 1.25).repeatForever(autoreverses: false)) {
            sweeping = true
        }
    }
}

private struct ElapsedTimeView: View {
    let startedAt: Date

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            Text(secondsLabel(for: max(0, context.date.timeIntervalSince(startedAt))))
                .font(Typo.caption)
                .monospacedDigit()
                .foregroundStyle(Theme.secondaryInk)
        }
        .accessibilityLabel("Laufzeit")
    }

    private func secondsLabel(for interval: TimeInterval) -> String {
        let total = Int(interval)
        let hours = total / 3_600
        let minutes = (total % 3_600) / 60
        let seconds = total % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        }
        return String(format: "%d:%02d", minutes, seconds)
    }
}

struct SelectionActionBar: View {
    let count: Int
    let bytes: Int64
    var detail: String?
    var isBusy = false
    var actionTitle = "In den Papierkorb"
    var onClear: (() -> Void)?
    let action: () -> Void

    var body: some View {
        HStack(spacing: 18) {
            VStack(alignment: .leading, spacing: 2) {
                Text(count == 0 ? "Nichts ausgewählt" : "\(count.formatted()) ausgewählt")
                    .font(Typo.headline)
                    .foregroundStyle(Theme.ink)
                Text(subtitle)
                    .font(Typo.caption)
                    .foregroundStyle(Theme.secondaryInk)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }

            Spacer(minLength: 16)

            if count > 0, let onClear {
                Button("Auswahl aufheben", action: onClear)
                    .buttonStyle(.plain)
                    .font(Typo.caption)
                    .foregroundStyle(Theme.accent)
                    .disabled(isBusy)
            }

            Button(action: action) {
                HStack(spacing: 8) {
                    if isBusy {
                        ProgressView().controlSize(.small)
                    }
                    Text(isBusy ? "Wird bewegt …" : actionTitle)
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(count == 0 || isBusy)
        }
        .padding(.horizontal, Theme.margin)
        .padding(.vertical, 12)
        .background(Theme.card)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(Theme.separator)
                .frame(height: 1)
        }
        .accessibilityElement(children: .contain)
    }

    private var subtitle: String {
        if let detail, !detail.isEmpty {
            return detail
        }
        guard count > 0 else {
            return "Wähle Objekte in der Liste aus. Nichts wird automatisch markiert."
        }
        return "\(Format.bytes(bytes)) · Papierkorb statt endgültigem Löschen"
    }
}
