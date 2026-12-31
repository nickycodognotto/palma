import AppKit

/// The shortcuts of a terminal on the Mac, as the bytes a program expects.
enum TerminalKeys {
    enum Action: Equatable {
        case send([UInt8])
        /// The screen and everything above it.
        case clear
    }

    /// Nil for what the library already answers.
    static func action(for event: NSEvent) -> Action? {
        let flags = event.modifierFlags.intersection([.command, .shift, .option, .control])
        let key = event.charactersIgnoringModifiers?.lowercased() ?? ""
        switch flags {
        case .control, [.control, .shift]:
            return control(key).map { .send([$0]) }
        case .command:
            switch event.keyCode {
            case 123: return .send([0x01]) // left: start of the line
            case 124: return .send([0x05]) // right: end of the line
            case 51: return .send([0x15]) // delete: the whole line
            default: return key == "k" || key == "l" ? .clear : nil
            }
        default:
            return nil
        }
    }

    private static func control(_ key: String) -> UInt8? {
        guard key.unicodeScalars.count == 1, let scalar = key.unicodeScalars.first else { return nil }
        switch scalar {
        case "a"..."z": return UInt8(scalar.value) - 0x60
        case " ", "@", "2": return 0x00
        case "[": return 0x1b
        case "\\": return 0x1c
        case "]": return 0x1d
        case "^", "6": return 0x1e
        case "_", "-", "/": return 0x1f
        default: return nil
        }
    }
}
