import SwiftUI
import AgentLink

struct QuotaCard: View {
    @ObservedObject var model: QuotaModel

    var body: some View {
        // It only exists while the panel is open, and wakes only when a quota resets.
        TimelineView(.explicit(model.changes)) { _ in
            content(fiveHour: model.fiveHour, weekly: model.weekly)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Palette.card, in: RoundedRectangle(cornerRadius: 16))
        }
    }

    @ViewBuilder
    private func content(fiveHour: ClaudeQuota.Window?, weekly: ClaudeQuota.Window?) -> some View {
        if !model.isConnected, fiveHour == nil, weekly == nil {
            Text("Ligue a cota em Ajustes, Conexões.")
                .font(.system(size: 13))
                .foregroundStyle(Palette.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 14)
        } else {
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                QuotaRow(name: "5 horas", window: fiveHour, now: model.now)
                Spacer(minLength: 12)
                QuotaRow(name: "Semanal", window: weekly, now: model.now)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14)
        }
    }
}

private struct QuotaRow: View {
    let name: String
    let window: ClaudeQuota.Window?
    let now: Date

    private var detail: String {
        guard let window else { return "Ainda sem leitura" }
        return window.resetsAt.map { ClaudeQuota.resetLabel($0, now: now, calendar: .current) } ?? ""
    }

    private var percent: String? {
        window.map { "\(Int($0.percent.rounded()))%" }
    }

    /// Between 0 and 1.
    private var fraction: CGFloat {
        let value: Double = (window?.percent ?? 0) / 100
        return CGFloat(min(max(value, 0), 1))
    }

    var body: some View {
        VStack(spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text(name)
                    .font(.system(size: 14))
                Text(detail)
                    .font(.system(size: 13))
                    .foregroundStyle(Palette.dim)
                Spacer(minLength: 4)
                if let percent {
                    Text(percent)
                        .font(.system(size: 14, weight: .semibold))
                        .monospacedDigit()
                }
            }
            .lineLimit(1)
            GeometryReader { space in
                Capsule()
                    .fill(Color(red: 0xe8 / 255, green: 0x89 / 255, blue: 0x6a / 255))
                    .frame(width: space.size.width * fraction)
            }
            .frame(height: 6)
            .background(.white.opacity(0.18))
            .clipShape(Capsule())
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name)
        .accessibilityValue([percent, detail].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ", "))
    }
}
