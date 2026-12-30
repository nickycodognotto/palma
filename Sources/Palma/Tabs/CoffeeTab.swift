import SwiftUI

struct CoffeeTab: TabContent {
    static let height: CGFloat = 130
    @ObservedObject private var model: CoffeeModel

    init(features: Features) {
        model = features.coffee
    }

    var body: some View {
        TabPlaceholder(tab: .coffee)
    }
}
