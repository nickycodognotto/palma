import SwiftUI
import Power

struct CoffeeTab: TabContent {
    static let height: CGFloat = 130
    @ObservedObject private var model: CoffeeModel

    init(features: Features) {
        model = features.coffee
    }

    var body: some View {
        HStack(spacing: 14) {
            CoffeeCup(size: 68, isOn: model.choice != nil)
            VStack(alignment: .leading, spacing: 10) {
                status
                chips
                screenRow
            }
        }
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Palette.card, in: RoundedRectangle(cornerRadius: 16))
    }

    private var status: some View {
        HStack {
            // The time only goes on while this tab is on screen.
            if let until = model.until {
                // Ticks on each whole minute before the end.
                TimelineView(.periodic(from: until.addingTimeInterval(-86_400), by: 60)) { timeline in
                    StatusLine(model: model, date: timeline.date)
                }
            } else {
                StatusLine(model: model, date: nil)
            }
            Spacer(minLength: 0)
            if model.choice != nil {
                Button("Desligar") { model.turnOff() }
                    .buttonStyle(CoffeeChip(isSelected: false))
                    .accessibilityLabel("Desligar o café")
            }
        }
        .frame(height: 26)
    }

    private var chips: some View {
        HStack(spacing: 5) {
            ForEach(Coffee.Choice.allCases, id: \.self) { choice in
                let isSelected = model.choice == choice
                let isUnavailable = choice == .untilAgentsFinish && !model.agentsWorking && !isSelected
                Button(title(choice)) { model.choose(choice) }
                    .buttonStyle(CoffeeChip(isSelected: isSelected))
                    .disabled(isUnavailable)
                    .opacity(isUnavailable ? 0.4 : 1)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                    .accessibilityHint(isUnavailable ? "Nenhum agente trabalhando" : "")
                    .help(isUnavailable ? "Nenhum agente trabalhando" : "")
            }
        }
    }

    private var screenRow: some View {
        HStack(spacing: 10) {
            Text("Deixar a tela apagar")
                .accessibilityHidden(true)
            // Drawn here, so it also shows in the pictures of the app.
            Button {
                model.setDisplayMaySleep(!model.displayMaySleep)
            } label: {
                Capsule()
                    .fill(model.displayMaySleep ? Palette.ok : .white.opacity(0.2))
                    .frame(width: 36, height: 22)
                    .overlay(alignment: model.displayMaySleep ? .trailing : .leading) {
                        Circle().fill(.white).frame(width: 16, height: 16).padding(3)
                    }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Deixar a tela apagar")
            .accessibilityValue(model.displayMaySleep ? "ligado" : "desligado")
            .accessibilityAddTraits(.isToggle)
            Spacer(minLength: 0)
            if !model.agentsWorking && model.choice != .untilAgentsFinish {
                Text("Nenhum agente trabalhando")
                    .foregroundStyle(Palette.dim)
            }
        }
        .font(.system(size: 13))
    }

    private func title(_ choice: Coffee.Choice) -> String {
        switch choice {
        case .m15: "15 min"
        case .m30: "30 min"
        case .h1: "1 h"
        case .h2: "2 h"
        case .h5: "5 h"
        case .noLimit: "Sem limite"
        case .untilAgentsFinish: "Até os agentes terminarem"
        }
    }
}

/// Takes the date so that each tick draws the text again.
private struct StatusLine: View {
    let model: CoffeeModel
    let date: Date?

    var body: some View {
        Text(model.statusText)
            .font(.system(size: 15, weight: .semibold))
            .monospacedDigit()
    }
}

private struct CoffeeChip: ButtonStyle {
    let isSelected: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .semibold))
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 10)
            .frame(height: 26)
            .foregroundStyle(isSelected ? Color(red: 0x26 / 255, green: 0x15 / 255, blue: 0x0a / 255) : .white)
            .background(isSelected ? NoticeSource.coffee.color : .white.opacity(configuration.isPressed ? 0.2 : 0.12),
                        in: RoundedRectangle(cornerRadius: 9))
            .contentShape(Rectangle())
    }
}
