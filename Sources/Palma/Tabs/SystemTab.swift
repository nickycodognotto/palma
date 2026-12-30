import SwiftUI

struct SystemTab: TabContent {
    static let height: CGFloat = 100
    @ObservedObject private var model: SystemModel

    init(features: Features) {
        model = features.system
    }

    var body: some View {
        TabPlaceholder(tab: .system)
    }
}
