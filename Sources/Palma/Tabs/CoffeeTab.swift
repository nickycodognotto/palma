import SwiftUI

struct CoffeeTab: TabContent {
    static let height: CGFloat = 130

    var body: some View {
        TabPlaceholder(tab: .coffee)
    }
}
