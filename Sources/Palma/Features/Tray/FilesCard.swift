import AppKit
import SwiftUI

/// The files of the tray, side by side.
struct FilesCard: View {
    @ObservedObject var model: TrayModel

    var body: some View {
        Group {
            if model.files.isEmpty {
                Text("Arraste um arquivo até o notch.")
                    .font(.system(size: 13))
                    .foregroundStyle(Palette.dim)
                    .multilineTextAlignment(.center)
                    .padding(8)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 4) {
                        ForEach(model.files, id: \.self, content: tile)
                    }
                    .padding(.horizontal, 8)
                    .frame(maxHeight: .infinity)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Palette.card, in: RoundedRectangle(cornerRadius: 16))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .onAppear { model.refresh() }
    }

    private func tile(_ url: URL) -> some View {
        let name = url.lastPathComponent
        let open = { _ = NSWorkspace.shared.open(url) }
        let reveal = { NSWorkspace.shared.activateFileViewerSelecting([url]) }
        let remove = { model.remove(url) }
        return VStack(spacing: 3) {
            Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
                .resizable()
                .frame(width: 44, height: 44)
            Text(name)
                .font(.system(size: 13))
                .lineLimit(1)
                .truncationMode(.tail)
        }
        .padding(.horizontal, 2)
        .padding(.vertical, 5)
        .frame(width: 80)
        .overlay {
            FileHandle(url: url, model: model, open: open, reveal: reveal, remove: remove)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(.default, open)
        .accessibilityAction(named: "Abrir", open)
        .accessibilityAction(named: "Mostrar no Finder", reveal)
        .accessibilityAction(named: "Tirar da Bandeja", remove)
    }
}

/// The mouse over a file. AppKit, because only a dragging source learns
/// whether the destination took the file.
private struct FileHandle: NSViewRepresentable {
    let url: URL
    let model: TrayModel
    let open: () -> Void
    let reveal: () -> Void
    let remove: () -> Void

    func makeNSView(context: Context) -> FileHandleView {
        FileHandleView(handle: self)
    }

    func updateNSView(_ view: FileHandleView, context: Context) {
        view.handle = self
        view.toolTip = url.lastPathComponent
    }
}

private final class FileHandleView: NSView {
    var handle: FileHandle
    /// Where the button went down, until a drag starts.
    private var pressed: NSPoint?

    init(handle: FileHandle) {
        self.handle = handle
        super.init(frame: .zero)
        toolTip = handle.url.lastPathComponent
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .openHand)
    }

    override func mouseDown(with event: NSEvent) {
        pressed = event.locationInWindow
        if event.clickCount == 2 { handle.open() }
    }

    override func mouseUp(with event: NSEvent) {
        pressed = nil
    }

    override func mouseDragged(with event: NSEvent) {
        // The session starts on the content of the window, which stays when the card goes away.
        guard let start = pressed, let content = window?.contentView,
              hypot(event.locationInWindow.x - start.x, event.locationInWindow.y - start.y) >= 4
        else { return }
        pressed = nil
        let item = NSDraggingItem(pasteboardWriter: handle.url as NSURL)
        let point = content.convert(event.locationInWindow, from: nil)
        item.setDraggingFrame(NSRect(x: point.x - 22, y: point.y - 22, width: 44, height: 44),
                              contents: NSWorkspace.shared.icon(forFile: handle.url.path))
        content.beginDraggingSession(with: [item], event: event,
                                     source: handle.model.dragOutSource(for: handle.url))
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        let menu = NSMenu()
        for (title, run) in [("Mostrar no Finder", handle.reveal), ("Tirar da Bandeja", handle.remove)] {
            let action = MenuAction(run)
            let item = NSMenuItem(title: title, action: #selector(MenuAction.choose), keyEquivalent: "")
            item.target = action
            // The target is weak, and the menu may outlive this view.
            item.representedObject = action
            menu.addItem(item)
        }
        return menu
    }

    /// A mouse wheel only turns up and down, so it also moves the row sideways.
    override func scrollWheel(with event: NSEvent) {
        guard abs(event.scrollingDeltaY) > abs(event.scrollingDeltaX),
              let scroll = enclosingScrollView, let row = scroll.documentView,
              row.frame.width > scroll.contentView.bounds.width
        else { return super.scrollWheel(with: event) }
        let step = event.hasPreciseScrollingDeltas ? event.scrollingDeltaY : event.scrollingDeltaY * 16
        let end = row.frame.width - scroll.contentView.bounds.width
        let x = min(max(scroll.contentView.bounds.origin.x - step, 0), end)
        scroll.contentView.scroll(to: NSPoint(x: x, y: scroll.contentView.bounds.origin.y))
        scroll.reflectScrolledClipView(scroll.contentView)
    }
}

private final class MenuAction: NSObject {
    private let run: () -> Void

    init(_ run: @escaping () -> Void) {
        self.run = run
    }

    @objc func choose() {
        run()
    }
}
