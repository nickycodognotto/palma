import AgentLink
import Combine
import Foundation

/// What the closed notch shows on each side.
struct ActivityContent: Equatable {
    enum Mark: Equatable { case music, agent(AgentSource), timer }
    enum Side: Equatable { case timer, working, playing, coffee }

    /// Left side.
    var mark: Mark?
    /// Left side, after the mark.
    var showsCup: Bool
    /// Right side.
    var side: Side?
}

@MainActor
final class ActivityModel: ObservableObject {
    /// `nil` without activity.
    @Published private(set) var content: ActivityContent?

    private let context: FeatureContext
    private let music: MusicModel
    private let clock: ClockModel
    private let agents: AgentsModel
    private let coffee: CoffeeModel
    private var changes: AnyCancellable?

    /// Whether there is activity to show with the notch closed. Called only when that changes.
    var onChange: (Bool) -> Void = { _ in }

    init(context: FeatureContext, music: MusicModel, clock: ClockModel,
         agents: AgentsModel, coffee: CoffeeModel) {
        self.context = context
        self.music = music
        self.clock = clock
        self.agents = agents
        self.coffee = coffee
    }

    func start() {
        guard changes == nil else { return }
        // `objectWillChange` comes before the change: read on the next turn of the run loop.
        changes = Publishers.MergeMany(music.objectWillChange, clock.objectWillChange,
                                       agents.objectWillChange, coffee.objectWillChange)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] in
                MainActor.assumeIsolated { self?.refresh() }
            }
        refresh()
    }

    /// Reads the models and the settings again.
    func refresh() {
        let new = read()
        guard new != content else { return }
        let had = content != nil
        content = new
        if had != (new != nil) { onChange(new != nil) }
    }

    private func read() -> ActivityContent? {
        let preferences = context.preferences
        let isPlaying = preferences.isOn(.closedMusic) && music.playing?.isPlaying == true
        let hasTimer = preferences.isOn(.closedTimer) && clock.countdown != nil
        let agent = preferences.isOn(.closedAgents)
            ? agents.sessions.first { $0.state == .working }?.source : nil
        let hasCoffee = preferences.isOn(.closedCoffee) && coffee.choice != nil

        let mark: ActivityContent.Mark? = if isPlaying {
            .music
        } else if let agent {
            .agent(agent)
        } else if hasTimer {
            .timer
        } else {
            nil
        }
        let side: ActivityContent.Side? = if hasTimer {
            .timer
        } else if agent != nil {
            .working
        } else if isPlaying {
            .playing
        } else if hasCoffee {
            .coffee
        } else {
            nil
        }
        guard mark != nil || side != nil || hasCoffee else { return nil }
        return ActivityContent(mark: mark, showsCup: hasCoffee, side: side)
    }
}
