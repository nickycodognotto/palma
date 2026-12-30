import AppKit
import SwiftUI

struct NotesTab: TabContent {
    static let height: CGFloat = 140
    /// The `--cafe` of the prototype, for the chosen destination.
    private static let chosen = Color(red: 0xed / 255, green: 0xbd / 255, blue: 0x8c / 255)
    private static let chosenText = Color(red: 0x26 / 255, green: 0x15 / 255, blue: 0x0a / 255)

    @ObservedObject private var model: NotesModel
    @Environment(\.setNotchTyping) private var setNotchTyping

    init(features: Features) {
        model = features.notes
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            NoteField(text: $model.draft) { model.save() }
                .padding(.horizontal, 12)
                .frame(height: 34)
                .background(Palette.card, in: RoundedRectangle(cornerRadius: 12))
            if !model.destinations.isEmpty {
                destinationRow
            }
            if let message = model.message {
                Text(message)
                    .font(.system(size: 13))
                    .foregroundStyle(Palette.danger)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            // The message takes the place of the older note.
            ForEach(Array(model.recent.prefix(model.message == nil ? 2 : 1).enumerated()), id: \.offset) {
                recentRow($0.element)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Palette.card, in: RoundedRectangle(cornerRadius: 16))
        // The draft stays in the model, so it may already be there when the tab comes back.
        .onAppear { setNotchTyping(!model.draft.isEmpty) }
        .onChange(of: model.draft) { _, draft in setNotchTyping(!draft.isEmpty) }
        .onDisappear { setNotchTyping(false) }
        .onChange(of: model.message) { _, message in
            if let message { AccessibilityNotification.Announcement(message).post() }
        }
    }

    private var destinationRow: some View {
        HStack(spacing: 5) {
            Text("Salvar em")
                .font(.system(size: 13))
                .foregroundStyle(Palette.dim)
                .fixedSize()
            ForEach(model.destinations, id: \.self, content: destinationButton)
        }
    }

    private func destinationButton(_ path: String) -> some View {
        let isChosen = path == model.destination
        return Button {
            model.choose(path)
        } label: {
            Text(NotesModel.name(of: path))
                .font(.system(size: 13, weight: .semibold))
                .lineLimit(1)
                .padding(.horizontal, 10)
                .frame(height: 26)
                .foregroundStyle(isChosen ? Self.chosenText : .white)
                .background(isChosen ? Self.chosen : .white.opacity(0.12),
                            in: RoundedRectangle(cornerRadius: 9))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Salvar em \(NotesModel.name(of: path))")
        .accessibilityAddTraits(isChosen ? .isSelected : [])
        .help(path)
    }

    private func recentRow(_ note: NotesModel.Saved) -> some View {
        HStack(spacing: 10) {
            Text(note.text)
                .foregroundStyle(.white)
                .lineLimit(1)
            Spacer(minLength: 0)
            Text(NotesModel.name(of: note.destination))
                .foregroundStyle(Palette.dim)
                .lineLimit(1)
                .layoutPriority(1)
        }
        .font(.system(size: 13))
        .accessibilityElement(children: .combine)
    }
}

/// An AppKit field, because a SwiftUI one stops editing on Enter. Here the cursor
/// stays, and the text of a note that failed is not left selected.
private struct NoteField: NSViewRepresentable {
    @Binding var text: String
    let onSubmit: () -> Void

    func makeNSView(context: Context) -> NSTextField {
        let field = NSTextField()
        let font = NSFont.systemFont(ofSize: 14)
        let placeholder = "Anotar no Obsidian e apertar Enter"
        field.placeholderAttributedString = NSAttributedString(
            string: placeholder, attributes: [.font: font, .foregroundColor: NSColor(Palette.dim)])
        field.font = font
        field.textColor = .white
        field.appearance = NSAppearance(named: .darkAqua)
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.usesSingleLineMode = true
        field.cell?.isScrollable = true
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        field.setAccessibilityLabel("Anotar no Obsidian")
        field.delegate = context.coordinator
        return field
    }

    func updateNSView(_ field: NSTextField, context: Context) {
        context.coordinator.field = self
        if field.stringValue != text { field.stringValue = text }
    }

    func makeCoordinator() -> Coordinator { Coordinator(field: self) }

    final class Coordinator: NSObject, NSTextFieldDelegate {
        var field: NoteField

        init(field: NoteField) {
            self.field = field
        }

        func controlTextDidChange(_ notification: Notification) {
            guard let control = notification.object as? NSTextField else { return }
            field.text = control.stringValue
        }

        func control(_ control: NSControl, textView: NSTextView, doCommandBy command: Selector) -> Bool {
            guard command == #selector(NSResponder.insertNewline(_:)) else { return false }
            field.onSubmit()
            return true
        }
    }
}
