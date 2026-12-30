import Foundation

@MainActor
final class PermissionsModel: ObservableObject {
    private let context: FeatureContext
    private let agents: AgentsModel

    init(context: FeatureContext, agents: AgentsModel) {
        self.context = context
        self.agents = agents
    }

    /// Returns the id of the question on screen, if there is one.
    @discardableResult
    func receive(_ payload: Data, answer: @escaping (Data?) -> Void) -> String? {
        answer(nil)
        return nil
    }

    /// Whoever asked is gone.
    func cancel(_ id: String) {}

    func isAsking(session: String) -> Bool { false }

    func preferencesChanged() {}
}
