import SwiftUI

struct NotesTab: TabContent {
    static let height: CGFloat = 140

    var body: some View {
        TabPlaceholder(tab: .notes)
    }
}
