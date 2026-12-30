import SwiftUI
import AgentLink

struct AgentsTab: TabContent {
    /// Three sessions fit; more than that scroll.
    static let height: CGFloat = 170
    private static let fitting = 3

    @ObservedObject private var model: AgentsModel
    private let quota: QuotaModel

    init(features: Features) {
        model = features.agents
        quota = features.quota
    }

    var body: some View {
        SplitRow(leading: 1.3, trailing: 1) {
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Palette.card, in: RoundedRectangle(cornerRadius: 16))
        } second: {
            QuotaCard(model: quota)
        }
    }

    @ViewBuilder private var content: some View {
        if model.sessions.isEmpty {
            Text(model.isClaudeConnected ? "Nenhum agente trabalhando agora."
                                         : "Conecte o Claude Code em Ajustes, Conexões.")
                .font(.system(size: 13))
                .foregroundStyle(Palette.secondary)
        } else if model.sessions.count > Self.fitting {
            ScrollView { rows }
        } else {
            rows.frame(maxHeight: .infinity, alignment: .top)
        }
    }

    private var rows: some View {
        VStack(spacing: 9) {
            ForEach(model.sessions, id: \.key) { session in
                // A question gets a second line while there is room for it.
                AgentRow(session: session, lines: session.state == .waiting && model.sessions.count < Self.fitting ? 2 : 1)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 13)
    }
}

private extension AgentEvent {
    var key: String { "\(source.rawValue)-\(session)" }

    var stateName: String {
        switch state {
        case .working: "Trabalhando"
        case .waiting: "Esperando você"
        case .finished, .ended: "Terminou"
        }
    }
}

private struct AgentRow: View {
    let session: AgentEvent
    let lines: Int

    private var source: NoticeSource { NoticeSource(session.source.rawValue) }
    private var message: String {
        session.message.split(whereSeparator: \.isNewline).joined(separator: " ")
    }

    var body: some View {
        HStack(spacing: 11) {
            SourceMark(source: source, size: 32)
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 5) {
                    Text(source.name)
                        .font(.system(size: 14, weight: .semibold))
                    Text(session.project)
                        .font(.system(size: 13))
                        .foregroundStyle(Palette.dim)
                }
                .lineLimit(1)
                Text(message.isEmpty ? session.stateName : message)
                    .font(.system(size: 13))
                    .foregroundStyle(Palette.secondary)
                    .lineLimit(lines)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            indicator.frame(width: 20, height: 20)
        }
        .frame(minHeight: 42)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([source.name, session.project, session.stateName, message]
            .filter { !$0.isEmpty }.joined(separator: ", "))
    }

    @ViewBuilder private var indicator: some View {
        switch session.state {
        case .working:
            Spinner(color: source.color)
        case .waiting:
            AttentionMark(color: source.color)
        case .finished, .ended:
            Image(systemName: "checkmark")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(source.color)
        }
    }
}

/// It only exists while the panel is open, so nothing turns with the notch closed.
private struct Spinner: View {
    let color: Color
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isTurning = false

    var body: some View {
        ZStack {
            Circle().stroke(.white.opacity(0.2), lineWidth: 2)
            Circle()
                .trim(from: 0, to: 0.25)
                .stroke(color, lineWidth: 2)
                .rotationEffect(.degrees(isTurning ? 270 : -90))
                .animation(reduceMotion ? nil : .linear(duration: 0.8).repeatForever(autoreverses: false),
                           value: isTurning)
        }
        .frame(width: 14, height: 14)
        .onAppear { isTurning = !reduceMotion }
    }
}

private struct AttentionMark: View {
    let color: Color
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Image(systemName: "exclamationmark.circle.fill")
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(color)
            .symbolEffect(.pulse, isActive: !reduceMotion)
    }
}
