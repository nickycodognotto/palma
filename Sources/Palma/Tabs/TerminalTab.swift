import SwiftUI

struct TerminalTab: TabContent {
    static let height: CGFloat = 230

    init(features: Features) {}

    var body: some View {
        TabPlaceholder(tab: .terminal)
    }
}
