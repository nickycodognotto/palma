import SwiftUI

struct NotesTab: TabContent {
    static let height: CGFloat = 140
    @ObservedObject private var model: NotesModel

    init(features: Features) {
        model = features.notes
    }

    var body: some View {
        TabPlaceholder(tab: .notes)
    }
}
