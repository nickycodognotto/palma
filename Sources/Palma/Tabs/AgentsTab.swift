import SwiftUI

struct AgentsTab: TabContent {
    static let height: CGFloat = 170
    @ObservedObject private var model: AgentsModel

    init(features: Features) {
        model = features.agents
    }

    var body: some View {
        TabPlaceholder(tab: .agents)
    }
}
