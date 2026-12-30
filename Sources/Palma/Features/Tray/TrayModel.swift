import AppKit
import Notices
import Shelf

/// The files of the tray and the drags that bring them in or take them out.
@MainActor
final class TrayModel: ObservableObject {
    /// How close to the top center of the screen a drag opens the drop area.
    private static let depth: CGFloat = 200
    private static let reach: CGFloat = 300

    /// Newest first.
    @Published private(set) var files: [URL]

    private let context: FeatureContext
    private let shelf: Shelf
    /// Files are being dragged near the notch, or stopped being.
    var onDrag: (Bool) -> Void = { _ in }

    /// The drag pasteboard keeps the last drag, so only a new count means a new one.
    private var endedDragCount = 0
    private var currentDragCount = 0
    private var dragHasFiles = false
    /// The screen whose drop area is showing.
    private var dropScreen: NSRect?
    private var isTargeted = false
    private var isReceiving = false
    /// Lives until the session ends, even if the card that started it is gone.
    private var dragSource: DragOutSource?
    /// Gives up on a file that was released over the notch and never arrived.
    private var giveUp: DispatchWorkItem?

    init(context: FeatureContext) {
        self.context = context
        shelf = Shelf(store: context.folder.appendingPathComponent("shelf.json"))
        files = shelf.files
    }

    func start() {
        endedDragCount = dragPasteboard.changeCount
    }

    /// Keeps the files that exist, without a notice. The files themselves stay where they are.
    func keep(_ urls: [URL]) {
        let existing = existing(urls)
        guard !existing.isEmpty else { return }
        shelf.add(existing)
        publish()
    }

    /// Keeps the files and says so.
    func drop(_ urls: [URL]) {
        let existing = existing(urls)
        guard !existing.isEmpty else { return }
        keep(existing)
        let paths = Set(existing.map { $0.resolvingSymlinksInPath().path })
        let kept = files.filter { paths.contains($0.path) }
        guard let first = kept.first else { return }
        let isOne = kept.count == 1
        context.notices.post(Notice(id: "tray-\(UUID().uuidString)", source: NoticeSource.tray.rawValue,
                                    title: isOne ? "\(first.lastPathComponent) guardado"
                                                 : "\(kept.count) arquivos guardados",
                                    detail: isOne ? "Está na aba Bandeja" : "Estão na aba Bandeja"))
    }

    func remove(_ url: URL) {
        shelf.remove(url)
        publish()
    }

    /// A file leaves the tray only if the place it was dragged to took it.
    func draggedOut(_ url: URL, accepted: Bool) {
        if accepted { remove(url) }
    }

    /// Follows renamed files and forgets the deleted ones.
    func refresh() {
        shelf.refresh()
        publish()
    }

    private func existing(_ urls: [URL]) -> [URL] {
        urls.filter { $0.isFileURL && FileManager.default.fileExists(atPath: $0.path) }
    }

    private func publish() {
        let current = shelf.files
        if current != files { files = current }
    }

    // MARK: Dragging in

    private var dragPasteboard: NSPasteboard { NSPasteboard(name: .drag) }

    /// The pointer moved with the button down, over the screen with this frame.
    func pointerDragged(at point: NSPoint, on screen: NSRect) {
        guard dragSource == nil, !isReceiving else { return }
        let pasteboard = dragPasteboard
        let count = pasteboard.changeCount
        guard count != endedDragCount else { return }
        if count != currentDragCount {
            currentDragCount = count
            dragHasFiles = false
        }
        let isNear = screen.maxY - point.y < Self.depth && abs(point.x - screen.midX) < Self.reach
        guard isNear else { return hideDropArea() }
        // The types may be written a little after the count changes.
        if !dragHasFiles {
            dragHasFiles = pasteboard.canReadObject(forClasses: [NSURL.self],
                                                    options: [.urlReadingFileURLsOnly: true])
        }
        guard dragHasFiles, dropScreen != screen else { return }
        hideDropArea()
        dropScreen = screen
        onDrag(true)
    }

    func pointerReleased() {
        guard dragSource == nil else { return }
        endedDragCount = dragPasteboard.changeCount
        guard dropScreen != nil else { return }
        // Released over the notch: the drop area stays until the file arrives.
        guard isTargeted || isReceiving else { return hideDropArea() }
        let work = DispatchWorkItem { [weak self] in
            MainActor.assumeIsolated { self?.hideDropArea() }
        }
        giveUp?.cancel()
        giveUp = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 3, execute: work)
    }

    /// The pointer with the files is over the drop area, or left it.
    func dropTargeted(_ targeted: Bool) {
        isTargeted = targeted
    }

    func receivingBegan() {
        isReceiving = true
    }

    func received(_ urls: [URL]) {
        endedDragCount = dragPasteboard.changeCount
        // Posted before the drag ends, so the notice is in line when the notch is free.
        drop(urls)
        hideDropArea()
    }

    private func hideDropArea() {
        giveUp?.cancel()
        giveUp = nil
        isTargeted = false
        isReceiving = false
        guard dropScreen != nil else { return }
        dropScreen = nil
        onDrag(false)
    }

    // MARK: Dragging out

    /// The source of a drag that starts in the tray. It does not open the drop area.
    func dragOutSource(for url: URL) -> NSDraggingSource {
        let source = DragOutSource { [weak self] accepted in
            guard let self else { return }
            self.dragSource = nil
            self.endedDragCount = self.dragPasteboard.changeCount
            self.draggedOut(url, accepted: accepted)
        }
        dragSource = source
        return source
    }
}

private final class DragOutSource: NSObject, NSDraggingSource {
    private let ended: (Bool) -> Void

    init(ended: @escaping (Bool) -> Void) {
        self.ended = ended
    }

    /// Never a move or a delete: the original file stays where it is.
    func draggingSession(_ session: NSDraggingSession,
                         sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
        context == .outsideApplication ? [.copy, .link] : []
    }

    func draggingSession(_ session: NSDraggingSession, endedAt screenPoint: NSPoint,
                         operation: NSDragOperation) {
        ended(!operation.isEmpty)
    }
}
