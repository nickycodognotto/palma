import SwiftUI

struct QuotaCard: View {
    @ObservedObject var model: QuotaModel

    var body: some View {
        Text("Ainda sem leitura")
            .font(.system(size: 13))
            .foregroundStyle(Palette.secondary)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Palette.card, in: RoundedRectangle(cornerRadius: 16))
    }
}
