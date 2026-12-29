import SwiftUI

struct TerminalTab: TabContent {
    static let height: CGFloat = 230

    var body: some View {
        TabPlaceholder(tab: .terminal)
    }
}
