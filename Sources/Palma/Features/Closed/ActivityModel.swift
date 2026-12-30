import Foundation

/// Placeholder until the feature is built: there is never activity.
@MainActor
final class ActivityModel: ObservableObject {
    private let context: FeatureContext
    private let music: MusicModel
    private let clock: ClockModel
    private let agents: AgentsModel
    private let coffee: CoffeeModel

    /// Whether there is activity to show with the notch closed.
    var onChange: (Bool) -> Void = { _ in }

    init(context: FeatureContext, music: MusicModel, clock: ClockModel,
         agents: AgentsModel, coffee: CoffeeModel) {
        self.context = context
        self.music = music
        self.clock = clock
        self.agents = agents
        self.coffee = coffee
    }

    func start() {}
    func refresh() {}
}
