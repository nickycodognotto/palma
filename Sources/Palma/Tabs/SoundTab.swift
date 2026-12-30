import SwiftUI

struct SoundTab: TabContent {
    static let height: CGFloat = 100

    init(features: Features) {}

    var body: some View {
        TabPlaceholder(tab: .sound)
    }
}
