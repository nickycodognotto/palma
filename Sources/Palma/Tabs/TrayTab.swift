import SwiftUI

struct TrayTab: TabContent {
    static let height: CGFloat = 150
    private let features: Features

    init(features: Features) {
        self.features = features
    }

    var body: some View {
        SplitRow(leading: 1, trailing: 1.9) {
            FilesCard(model: features.tray)
        } second: {
            ClipsCard(model: features.clips)
        }
    }
}
