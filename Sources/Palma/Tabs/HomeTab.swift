import SwiftUI

struct HomeTab: TabContent {
    static let height: CGFloat = 118
    private let features: Features

    init(features: Features) {
        self.features = features
    }

    var body: some View {
        SplitRow(leading: 1.3, trailing: 1) {
            MusicCard(model: features.music)
        } second: {
            ClockCard(model: features.clock)
        }
    }
}
