import SwiftUI

/// Placeholder until the feature is built.
///
/// It fills the whole shape of the notch. The top belongs to the closed notch,
/// so the content stays at the bottom, `NoticeLayout.height(of:)` tall.
struct NoticeView: View {
    @ObservedObject var center: NoticeCenter

    var body: some View {
        Text(center.current?.title ?? "")
            .font(.system(size: 13, weight: .semibold))
            .lineLimit(1)
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity)
            .frame(height: NoticeLayout.height(of: center.current))
            .frame(maxHeight: .infinity, alignment: .bottom)
    }
}
