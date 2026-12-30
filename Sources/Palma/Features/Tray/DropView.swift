import SwiftUI
import UniformTypeIdentifiers

/// The drop area shown while files are dragged near the notch.
///
/// It fills the whole shape of the notch. The top belongs to the closed notch,
/// so the content stays at the bottom, in the 50 points below it.
struct DropView: View {
    @ObservedObject var model: TrayModel
    @State private var isTargeted = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let coral = Color(red: 1, green: 0x9a / 255, blue: 0x76 / 255)

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "arrow.down")
                .font(.system(size: 16, weight: .semibold))
                .scaleEffect(isTargeted && !reduceMotion ? 1.25 : 1)
                .offset(y: isTargeted && !reduceMotion ? 3 : 0)
                .accessibilityHidden(true)
            Text("Solte para guardar")
                .font(.system(size: 13, weight: .semibold))
        }
        .foregroundStyle(isTargeted ? .white : Palette.secondary)
        .frame(maxWidth: .infinity)
        .frame(height: 42)
        .background(isTargeted ? Self.coral.opacity(0.16) : .clear, in: RoundedRectangle(cornerRadius: 16))
        .overlay {
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(isTargeted ? Self.coral : .white.opacity(0.35),
                              style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
        }
        .padding([.horizontal, .bottom], 8)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: isTargeted)
        .frame(maxHeight: .infinity, alignment: .bottom)
        // The whole notch takes the files, not only the dashed box.
        .contentShape(Rectangle())
        .onDrop(of: [.fileURL], isTargeted: $isTargeted, perform: receive)
        .onChange(of: isTargeted) { _, targeted in model.dropTargeted(targeted) }
    }

    private func receive(_ providers: [NSItemProvider]) -> Bool {
        let files = providers.filter { $0.canLoadObject(ofClass: URL.self) }
        guard !files.isEmpty else { return false }
        model.receivingBegan()
        let group = DispatchGroup()
        let lock = NSLock()
        var urls = [URL?](repeating: nil, count: files.count)
        for (index, provider) in files.enumerated() {
            group.enter()
            _ = provider.loadObject(ofClass: URL.self) { url, _ in
                lock.withLock { urls[index] = url }
                group.leave()
            }
        }
        group.notify(queue: .main) { [model] in
            MainActor.assumeIsolated { model.received(urls.compactMap { $0 }) }
        }
        return true
    }
}
