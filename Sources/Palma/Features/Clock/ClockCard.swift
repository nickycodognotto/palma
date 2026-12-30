import SwiftUI
import Clock

/// Timer on top, alarm below. Choosing a time takes the whole card for a moment,
/// without menus or fields that could leave the notch.
struct ClockCard: View {
    @ObservedObject var model: ClockModel
    @State private var editing: Editing?

    private enum Editing {
        case timer, alarm
    }

    var body: some View {
        Group {
            switch editing {
            case .timer:
                TimeEditor(title: "Outro tempo", confirm: "Começar", hour: 0, minute: 10, allowsZero: false) {
                    model.startTimer(seconds: Double($0 * 3600 + $1 * 60))
                    editing = nil
                } cancel: {
                    editing = nil
                }
            case .alarm:
                TimeEditor(title: "Alarme", confirm: "Ok", hour: model.alarm.hour, minute: model.alarm.minute,
                           allowsZero: true) {
                    model.setAlarm(hour: $0, minute: $1)
                    editing = nil
                } cancel: {
                    editing = nil
                }
            case nil:
                overview
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Palette.card, in: RoundedRectangle(cornerRadius: 16))
    }

    private var overview: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 5) {
                Text("Timer")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Palette.secondary)
                    .accessibilityHidden(true)
                digits
                    .padding(.leading, 3)
                Spacer(minLength: 0)
                if let countdown = model.countdown {
                    if countdown.isPaused {
                        Chip("Continuar", label: "Continuar o timer") { model.resumeTimer() }
                    } else {
                        Chip("Pausar", label: "Pausar o timer") { model.pauseTimer() }
                    }
                    Chip("Parar", label: "Parar o timer") { model.stopTimer() }
                }
            }
            .frame(height: 26)
            Spacer(minLength: 0)
            if model.countdown == nil {
                HStack(spacing: 5) {
                    Chip("5 min", label: "Começar timer de 5 minutos") { model.startTimer(seconds: 300) }
                    Chip("25 min", label: "Começar timer de 25 minutos") { model.startTimer(seconds: 1500) }
                    Chip("1 h", label: "Começar timer de 1 hora") { model.startTimer(seconds: 3600) }
                    Chip("Outro", label: "Escolher outro tempo") { editing = .timer }
                }
                Spacer(minLength: 0)
            }
            alarmRow
        }
    }

    @ViewBuilder private var digits: some View {
        if let countdown = model.countdown, !countdown.isPaused {
            // Ticks when the shown second changes, and only while this is on screen.
            let fraction = model.remaining.truncatingRemainder(dividingBy: 1)
            TimelineView(.periodic(from: Date().addingTimeInterval(fraction - 1), by: 1)) { _ in
                timeText(model.remaining)
            }
        } else {
            timeText(model.remaining)
        }
    }

    private func timeText(_ seconds: Double) -> some View {
        let label = Countdown.label(seconds)
        return Text(label)
            .font(.system(size: 22, weight: .semibold))
            .monospacedDigit()
            .foregroundStyle(.white)
            .lineLimit(1)
            .fixedSize()
            .accessibilityLabel("Tempo restante")
            .accessibilityValue(label)
    }

    private var alarmRow: some View {
        let time = String(format: "%02d:%02d", model.alarm.hour, model.alarm.minute)
        return HStack(spacing: 6) {
            Text("Alarme")
                .font(.system(size: 13))
                .foregroundStyle(Palette.secondary)
                .accessibilityHidden(true)
            Chip(time, label: "Alarme às \(time). Trocar o horário") { editing = .alarm }
            Spacer(minLength: 0)
            AlarmSwitch(label: "Alarme das \(time)",
                        isOn: Binding(get: { model.isAlarmOn }, set: { model.setAlarmOn($0) }))
        }
    }
}

/// Hours and minutes with buttons. Holding one repeats it.
private struct TimeEditor: View {
    let title: String
    let confirm: String
    let allowsZero: Bool
    let done: (Int, Int) -> Void
    let cancel: () -> Void
    @State private var hour: Int
    @State private var minute: Int

    init(title: String, confirm: String, hour: Int, minute: Int, allowsZero: Bool,
         done: @escaping (Int, Int) -> Void, cancel: @escaping () -> Void) {
        self.title = title
        self.confirm = confirm
        self.allowsZero = allowsZero
        self.done = done
        self.cancel = cancel
        _hour = State(initialValue: hour)
        _minute = State(initialValue: minute)
    }

    var body: some View {
        VStack(spacing: 0) {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Palette.secondary)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            HStack(spacing: 14) {
                field($hour, count: 24, unit: "h", name: "hora")
                field($minute, count: 60, unit: "min", name: "minuto")
            }
            Spacer(minLength: 0)
            HStack(spacing: 5) {
                Chip("Cancelar", label: "Cancelar", action: cancel)
                Chip(confirm, label: confirm) { done(hour, minute) }
                    .disabled(!allowsZero && hour == 0 && minute == 0)
            }
        }
    }

    private func field(_ value: Binding<Int>, count: Int, unit: String, name: String) -> some View {
        HStack(spacing: 4) {
            Chip("−", label: "Diminuir \(name)") {
                value.wrappedValue = (value.wrappedValue + count - 1) % count
            }
            Text("\(value.wrappedValue) \(unit)")
                .font(.system(size: 15, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(.white)
                .frame(width: 50)
            Chip("+", label: "Aumentar \(name)") {
                value.wrappedValue = (value.wrappedValue + 1) % count
            }
        }
        .buttonRepeatBehavior(.enabled)
    }
}

private struct Chip: View {
    let title: String
    let label: String
    let action: () -> Void
    @Environment(\.isEnabled) private var isEnabled

    init(_ title: String, label: String, action: @escaping () -> Void) {
        self.title = title
        self.label = label
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .monospacedDigit()
                .lineLimit(1)
                .fixedSize()
                .padding(.horizontal, 9)
                .frame(minWidth: 26, minHeight: 26)
                .background(.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 9))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(.white)
        .opacity(isEnabled ? 1 : 0.4)
        .accessibilityLabel(label)
    }
}

/// Drawn here because the system switch looks off in a panel that is not key.
private struct AlarmSwitch: View {
    let label: String
    @Binding var isOn: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button { isOn.toggle() } label: {
            Capsule()
                .fill(isOn ? Palette.ok : .white.opacity(0.2))
                .frame(width: 36, height: 22)
                .overlay(alignment: isOn ? .trailing : .leading) {
                    Circle().fill(.white).padding(3)
                }
                .animation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.75), value: isOn)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityRepresentation { Toggle(label, isOn: $isOn) }
    }
}
