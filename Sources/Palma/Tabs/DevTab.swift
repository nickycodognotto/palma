import SwiftUI

struct DevTab: TabContent {
    static let height: CGFloat = 180
    @ObservedObject private var model: DevModel

    init(features: Features) {
        model = features.dev
    }

    var body: some View {
        TabPlaceholder(tab: .dev)
    }
}
