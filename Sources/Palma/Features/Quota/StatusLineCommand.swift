import Foundation
import LocalLink

/// `palma statusline`, which Claude Code runs to draw its status line.
enum StatusLineCommand {
    static func run(_ arguments: [String], input: Data, send: (Command) throws -> Void,
                    output: (Data) -> Void) -> Int32 {
        0
    }
}
