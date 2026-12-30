import ImageIO
import SwiftUI
import Clipboard

/// What was copied: search, count, "Limpar" and the items in two columns.
struct ClipsCard: View {
    @ObservedObject var model: ClipsModel
    @Environment(\.setNotchTyping) private var setNotchTyping
    @State private var copied: UUID?
    /// The order on screen while "Copiado" shows, so the item does not jump away from the pointer.
    @State private var heldOrder: [UUID]?
    @State private var release: Task<Void, Never>?
    /// The tooltip does not show while Palma is not the active app, so the card says it too.
    @State private var isShowingPinLimit = false
    @State private var pinLimitDismissal: Task<Void, Never>?

    private static let pinLimitHelp = "Limite de 10 fixados. Desafixe um para fixar outro."
    private static let pinColor = Color(red: 1, green: 0x9a / 255, blue: 0x76 / 255)

    var body: some View {
        VStack(spacing: 7) {
            header
            list
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 13)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay(alignment: .bottom) {
            if isShowingPinLimit { pinLimitNotice }
        }
        .background(Palette.card, in: RoundedRectangle(cornerRadius: 16))
        .onAppear {
            model.refreshAccess()
            setNotchTyping(!model.query.isEmpty)
        }
        .onChange(of: model.query) { _, query in
            showNewOrder()
            setNotchTyping(!query.isEmpty)
        }
        .onDisappear {
            showNewOrder()
            hidePinLimit()
            model.query = ""
            setNotchTyping(false)
        }
    }

    private var header: some View {
        HStack(spacing: 10) {
            TextField("Buscar no que você copiou", text: $model.query)
                .textFieldStyle(.plain)
                .font(.system(size: 13))
                .padding(.horizontal, 12)
                .frame(height: 28)
                .background(Palette.card, in: RoundedRectangle(cornerRadius: 9))
                .accessibilityLabel("Buscar na área de transferência")
            Text("\(model.history.items.count) de 20")
                .font(.system(size: 13))
                .foregroundStyle(Palette.dim)
                .monospacedDigit()
                .fixedSize()
            Button {
                showNewOrder()
                model.clear()
                model.query = ""
            } label: {
                Text("Limpar")
                    .font(.system(size: 13, weight: .semibold))
                    .padding(.horizontal, 10)
                    .frame(height: 26)
                    .background(.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 9))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Limpar o que não está fixado")
            .help("Apaga tudo, menos os fixados")
        }
    }

    private var list: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 5) {
                if model.isAccessDenied {
                    note("Permita a colagem em Ajustes do Sistema, Privacidade e Segurança.")
                }
                if !items.isEmpty {
                    let columns = Array(repeating: GridItem(.flexible(), spacing: 5), count: 2)
                    LazyVGrid(columns: columns, spacing: 5) {
                        ForEach(items, content: row)
                    }
                } else if !model.query.isEmpty {
                    note("Nada encontrado.")
                } else if !model.isAccessDenied {
                    note("Nada copiado ainda.")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var items: [ClipItem] {
        let visible = model.visible
        guard let heldOrder else { return visible }
        let place = Dictionary(uniqueKeysWithValues: heldOrder.enumerated().map { ($1, $0) })
        return visible.sorted { place[$0.id, default: -1] < place[$1.id, default: -1] }
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 13))
            .foregroundStyle(Palette.dim)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var pinLimitNotice: some View {
        Text(Self.pinLimitHelp)
            .font(.system(size: 13, weight: .semibold))
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Color(white: 0.2), in: RoundedRectangle(cornerRadius: 9))
            .padding(8)
            .allowsHitTesting(false)
    }

    private func togglePin(_ item: ClipItem) {
        showNewOrder()
        hidePinLimit()
        // Only pinning can be refused, and only at the limit.
        guard !model.setPinned(!item.pinned, item), !item.pinned else { return }
        isShowingPinLimit = true
        AccessibilityNotification.Announcement(Self.pinLimitHelp).post()
        pinLimitDismissal = Task {
            try? await Task.sleep(for: .seconds(3))
            guard !Task.isCancelled else { return }
            hidePinLimit()
        }
    }

    private func hidePinLimit() {
        pinLimitDismissal?.cancel()
        pinLimitDismissal = nil
        isShowingPinLimit = false
    }

    private func row(_ item: ClipItem) -> some View {
        let isAtLimit = !item.pinned && model.history.items.filter(\.pinned).count >= 10
        return HStack(spacing: 4) {
            Button { copy(item) } label: {
                label(of: item)
                    .font(.system(size: 13, design: .monospaced))
                    .lineLimit(1)
                    .padding(.horizontal, 9)
                    .frame(maxWidth: .infinity, minHeight: 32, maxHeight: 32, alignment: .leading)
                    .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 9))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(copied == item.id ? "Copiado" : "Copiar \(name(of: item))")
            .accessibilityAction(named: "Remover") { model.remove(item) }
            .contextMenu {
                Button("Remover") { model.remove(item) }
            }

            Button { togglePin(item) } label: {
                Image(systemName: item.pinned ? "pin.fill" : "pin")
                    .font(.system(size: 12))
                    .frame(width: 24, height: 26)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(item.pinned ? Self.pinColor : Palette.dim)
            .accessibilityLabel("\(item.pinned ? "Desafixar" : "Fixar") \(name(of: item))")
            .help(isAtLimit ? Self.pinLimitHelp : item.pinned ? "Desafixar" : "Fixar")
        }
    }

    @ViewBuilder private func label(of item: ClipItem) -> some View {
        if copied == item.id {
            Text("Copiado")
        } else {
            switch item.content {
            case .text(let text):
                Text(Self.line(text))
            case .image(let data):
                HStack(spacing: 6) {
                    let preview = ClipPreview.of(item.id, data: data)
                    if let image = preview.image {
                        Image(decorative: image, scale: 2)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 34, height: 18)
                            .clipShape(RoundedRectangle(cornerRadius: 4))
                    }
                    Text(preview.name)
                }
            }
        }
    }

    private func name(of item: ClipItem) -> String {
        switch item.content {
        case .text(let text): Self.line(text)
        case .image(let data): ClipPreview.of(item.id, data: data).name
        }
    }

    /// The beginning of a text, in one line. The whole text may be huge.
    private static func line(_ text: String) -> String {
        String(text.drop(while: \.isWhitespace).prefix(200).map { $0.isNewline ? " " : $0 })
    }

    private func copy(_ item: ClipItem) {
        let order = items.map(\.id)
        release?.cancel()
        model.copy(item)
        heldOrder = order
        copied = item.id
        AccessibilityNotification.Announcement("Copiado").post()
        release = Task {
            try? await Task.sleep(for: .milliseconds(700))
            guard !Task.isCancelled else { return }
            showNewOrder()
        }
    }

    private func showNewOrder() {
        release?.cancel()
        release = nil
        copied = nil
        heldOrder = nil
    }
}

/// The miniature and the size of a copied image, decoded once.
private final class ClipPreview {
    let image: CGImage?
    let name: String

    private static let cache: NSCache<NSUUID, ClipPreview> = {
        let cache = NSCache<NSUUID, ClipPreview>()
        cache.countLimit = 20
        return cache
    }()

    private init(_ data: Data) {
        let source = CGImageSourceCreateWithData(data as CFData, nil)
        let properties = source.flatMap { CGImageSourceCopyPropertiesAtIndex($0, 0, nil) } as? [CFString: Any]
        if let width = properties?[kCGImagePropertyPixelWidth] as? Int,
           let height = properties?[kCGImagePropertyPixelHeight] as? Int {
            name = "Imagem \(width) × \(height)"
        } else {
            name = "Imagem"
        }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: 96,
        ]
        image = source.flatMap { CGImageSourceCreateThumbnailAtIndex($0, 0, options as CFDictionary) }
    }

    static func of(_ id: UUID, data: Data) -> ClipPreview {
        if let cached = cache.object(forKey: id as NSUUID) { return cached }
        let preview = ClipPreview(data)
        cache.setObject(preview, forKey: id as NSUUID)
        return preview
    }
}
