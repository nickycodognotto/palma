import SwiftUI

/// Placeholder until the feature is built.
///
/// It fills the whole shape of the notch. The top belongs to the closed notch,
/// so the content stays at the bottom, in the 50 points below it.
struct DropView: View {
    @ObservedObject var model: TrayModel

    var body: some View {
        Text("Solte para guardar")
            .font(.system(size: 13, weight: .semibold))
            .frame(maxWidth: .infinity)
            .frame(height: 50)
            .frame(maxHeight: .infinity, alignment: .bottom)
    }
}
