import AppKit
import SwiftUI
import AgentLink
import Clock

/// The two sides of the closed notch. The middle stays empty: the real notch covers it.
/// The button around it takes its label from here.
struct ActivityView: View {
    private static let sideWidth: CGFloat = 60
    private static let markSize: CGFloat = 20

    let features: Features
    @ObservedObject private var activity: ActivityModel
    @ObservedObject private var music: MusicModel
    @ObservedObject private var clock: ClockModel
    @ObservedObject private var agents: AgentsModel
    @ObservedObject private var coffee: CoffeeModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(features: Features) {
        self.features = features
        activity = features.activity
        music = features.music
        clock = features.clock
        agents = features.agents
        coffee = features.coffee
    }

    var body: some View {
        TimelineView(schedule) { timeline in
            HStack(spacing: 0) {
                left
                    .frame(width: Self.sideWidth - 12, alignment: .leading)
                    .padding(.leading, 12)
                    .clipped()
                Spacer(minLength: 0)
                right(at: timeline.date)
                    .frame(width: Self.sideWidth - 12, alignment: .trailing)
                    .padding(.trailing, 12)
                    .clipped()
            }
            .frame(maxHeight: .infinity)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(label(at: timeline.date))
        }
    }

    /// Once a second for a running timer, once a minute for the coffee, and only while
    /// the view is on screen. Anything else does not tick.
    private var schedule: Ticks {
        let now = Date()
        switch activity.content?.side {
        case .timer where clock.countdown?.isPaused == false:
            return Ticks(remaining: clock.remaining, step: 1, now: now)
        case .coffee:
            guard let until = coffee.until else { return Ticks() }
            return Ticks(remaining: until.timeIntervalSince(features.context.now()), step: 60, now: now)
        default:
            return Ticks()
        }
    }

    @ViewBuilder private var left: some View {
        HStack(spacing: 6) {
            switch activity.content?.mark {
            case .music: cover
            case let .agent(source): SourceMark(source: NoticeSource(source.rawValue), size: Self.markSize)
            case .timer: SourceMark(source: .timer, size: Self.markSize)
            case nil: EmptyView()
            }
            if activity.content?.showsCup == true {
                CoffeeCup(size: 18, isOn: true)
            }
        }
    }

    private var cover: some View {
        ZStack {
            Color(white: 0.2)
            if let image = music.track?.cover {
                Image(decorative: image, scale: 1)
                    .resizable()
                    .scaledToFill()
            } else {
                Image(systemName: "music.note")
                    .font(.system(size: 11, weight: .semibold))
            }
        }
        .frame(width: Self.markSize, height: Self.markSize)
        .clipShape(RoundedRectangle(cornerRadius: Self.markSize * 0.22))
    }

    @ViewBuilder private func right(at date: Date) -> some View {
        switch activity.content?.side {
        case .timer:
            text(timerLabel(at: date), color: NoticeSource.timer.color)
        case .working:
            Spinner(color: workingColor, isStill: reduceMotion)
        case .playing:
            Equalizer(color: musicColor, isStill: reduceMotion)
        case .coffee:
            text(coffee.remainingLabel, color: NoticeSource.coffee.color)
        case nil:
            EmptyView()
        }
    }

    private func text(_ string: String, color: Color) -> some View {
        Text(string)
            .font(.system(size: 13).monospacedDigit())
            .foregroundStyle(color)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
    }

    private func timerLabel(at date: Date) -> String {
        guard let countdown = clock.countdown else { return "" }
        // A paused timer ignores the date; a running one has a date from the schedule.
        return Countdown.label(countdown.remaining(at: schedule.isIdle ? features.context.now() : date))
    }

    private var workingSource: AgentSource? {
        agents.sessions.first { $0.state == .working }?.source
    }

    private var workingColor: Color {
        workingSource.map { NoticeSource($0.rawValue).color } ?? .white
    }

    private var musicColor: Color {
        guard let track = music.track, track.cover != nil else { return NoticeSource.command.color }
        let tint = track.palette.tint
        return Color(red: tint.r, green: tint.g, blue: tint.b)
    }

    /// Everything that is going on, even what has no room on the sides.
    private func label(at date: Date) -> String {
        guard let content = activity.content else { return "Sem atividade" }
        var parts: [String] = []
        if content.mark == .music || content.side == .playing {
            let title = music.playing?.title ?? ""
            parts.append(title.isEmpty ? "Música tocando" : "Tocando \(title)")
        }
        if content.side == .timer {
            let state = clock.countdown?.isPaused == true ? "Timer pausado" : "Timer"
            parts.append("\(state), \(timerLabel(at: date))")
        }
        if let source = workingSource, features.context.preferences.isOn(.closedAgents) {
            parts.append("\(NoticeSource(source.rawValue).name) trabalhando")
        }
        if content.showsCup {
            parts.append(coffee.statusText)
        }
        return parts.joined(separator: ". ")
    }
}

/// Redraws each time the time left crosses a multiple of `step`. Without one, never again.
private struct Ticks: TimelineSchedule {
    private var first: Date?
    private var step: TimeInterval = 0

    var isIdle: Bool { first == nil }

    init() {}

    init(remaining: TimeInterval, step: TimeInterval, now: Date) {
        self.step = step
        // The last crossing, already past, with a little slack so the next ones are certainly over.
        first = now.addingTimeInterval(remaining.truncatingRemainder(dividingBy: step) - step + 0.02)
    }

    func entries(from startDate: Date, mode: TimelineScheduleMode) -> AnySequence<Date> {
        guard let first else { return AnySequence([startDate]) }
        let step = step
        let passed = max(0, ((startDate.timeIntervalSince(first)) / step).rounded(.down))
        let start = first.addingTimeInterval(passed * step)
        return AnySequence(sequence(first: start) { $0.addingTimeInterval(step) })
    }
}

/// The four bars of the music. Core Animation moves them, so the app does not redraw.
private struct Equalizer: View {
    let color: Color
    let isStill: Bool

    var body: some View {
        Group {
            if isStill {
                HStack(spacing: 2) {
                    ForEach(Array([8.0, 13, 10, 6].enumerated()), id: \.offset) { _, height in
                        Capsule().fill(color).frame(width: 3, height: height)
                    }
                }
            } else {
                Bars(color: color)
            }
        }
        .frame(width: 18, height: 16)
    }

    private struct Bars: NSViewRepresentable {
        let color: Color

        func makeNSView(context: Context) -> BarsView { BarsView() }

        func updateNSView(_ view: BarsView, context: Context) {
            view.color = NSColor(color).cgColor
        }
    }

    private final class BarsView: AnimatedView {
        private let bars = (0..<4).map { _ in CALayer() }

        var color: CGColor? {
            didSet { bars.forEach { $0.backgroundColor = color } }
        }

        init() {
            super.init(frame: .zero)
            for (index, bar) in bars.enumerated() {
                bar.frame = CGRect(x: CGFloat(index) * 5, y: 0, width: 3, height: 16)
                bar.cornerRadius = 1.5
                bar.transform = CATransform3DMakeScale(1, 0.2, 1)
                layer?.addSublayer(bar)
            }
        }

        required init?(coder: NSCoder) { nil }

        override func animate() {
            for (bar, duration) in zip(bars, [0.9, 0.62, 0.76, 0.54]) {
                let animation = CABasicAnimation(keyPath: "transform.scale.y")
                animation.fromValue = 0.2
                animation.toValue = 1
                animation.duration = duration
                animation.autoreverses = true
                animation.repeatCount = .infinity
                animation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                bar.add(animation, forKey: "bounce")
            }
        }
    }
}

/// The turning circle of an agent at work, also moved by Core Animation.
private struct Spinner: View {
    let color: Color
    let isStill: Bool

    var body: some View {
        Group {
            if isStill {
                ZStack {
                    Circle().stroke(.white.opacity(0.2), lineWidth: 2)
                    Circle().trim(from: 0.625, to: 0.875).stroke(color, lineWidth: 2)
                }
                .padding(1)
            } else {
                Ring(color: color)
            }
        }
        .frame(width: 14, height: 14)
    }

    private struct Ring: NSViewRepresentable {
        let color: Color

        func makeNSView(context: Context) -> RingView { RingView() }

        func updateNSView(_ view: RingView, context: Context) {
            view.color = NSColor(color).cgColor
        }
    }

    private final class RingView: AnimatedView {
        private let track = CAShapeLayer()
        private let arc = CAShapeLayer()

        var color: CGColor? {
            didSet { arc.strokeColor = color }
        }

        init() {
            super.init(frame: .zero)
            let circle = CGMutablePath()
            circle.addEllipse(in: CGRect(x: 1, y: 1, width: 12, height: 12))
            let top = CGMutablePath()
            top.addArc(center: CGPoint(x: 7, y: 7), radius: 6,
                       startAngle: .pi / 4, endAngle: .pi * 3 / 4, clockwise: false)
            track.path = circle
            track.strokeColor = CGColor(gray: 1, alpha: 0.2)
            arc.path = top
            for shape in [track, arc] {
                shape.frame = CGRect(x: 0, y: 0, width: 14, height: 14)
                shape.fillColor = nil
                shape.lineWidth = 2
                layer?.addSublayer(shape)
            }
        }

        required init?(coder: NSCoder) { nil }

        override func animate() {
            let turn = CABasicAnimation(keyPath: "transform.rotation.z")
            turn.fromValue = 0
            // Negative is clockwise here.
            turn.toValue = -2 * Double.pi
            turn.duration = 0.8
            turn.repeatCount = .infinity
            arc.add(turn, forKey: "turn")
        }
    }
}

/// A layer view that starts its animations whenever it gets into a window, and lets clicks through.
private class AnimatedView: NSView {
    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
    }

    required init?(coder: NSCoder) { nil }

    func animate() {}

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window != nil { animate() }
    }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}
