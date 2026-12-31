import AppKit
import SwiftUI

/// The foot of the settings window, below every tab: the version, and the installer of a new one.
struct UpdatesBar: View {
    @ObservedObject var model: UpdatesModel
    @State private var downloaded = false

    var body: some View {
        HStack(spacing: 12) {
            if case .available = model.status {
                Image(systemName: "arrow.down.circle.fill").font(.system(size: 22)).foregroundStyle(.tint)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title).fontWeight(.semibold)
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
            Spacer()
            Toggle("Procurar ao abrir os Ajustes", isOn: Binding(
                get: { model.isAutomatic }, set: { model.setAutomatic($0) }))
                .toggleStyle(.checkbox)
            if case .available = model.status {
                Button("Baixar instalador") {
                    downloaded = NSWorkspace.shared.open(UpdatesModel.installer)
                }
                .buttonStyle(.borderedProminent)
            } else {
                Button("Procurar agora") { Task { await model.check() } }
                    .disabled(model.version == nil || model.status == .checking)
            }
        }
        .padding(.horizontal, 20)
        .frame(height: 56)
    }

    private var title: String {
        if case let .available(version) = model.status { return "Versão \(version) disponível" }
        return model.version.map { "Palma \($0)" } ?? "Palma"
    }

    private var detail: String {
        switch model.status {
        case .unknown: model.version == nil ? "Para procurar versões novas, abra o Palma.app." : "Versão instalada."
        case .checking: "Procurando versão nova…"
        case .current: "Você já tem a versão mais nova."
        case .failed: "Não consegui consultar o GitHub. Tente de novo."
        case .available: downloaded ? "Saia do Palma e arraste o novo para Aplicativos."
                                    : "Você tem a \(model.version ?? "")."
        }
    }
}
