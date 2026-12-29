import SwiftUI

struct TrayTab: TabContent {
    static let height: CGFloat = 150

    var body: some View {
        TabPlaceholder(tab: .tray)
    }
}
