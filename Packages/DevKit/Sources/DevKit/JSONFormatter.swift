/// Validates and re-indents JSON by copying its tokens, so nothing is rewritten.
struct JSONFormatter {
    private let bytes: [UInt8]
    private var index = 0
    private var output: [UInt8] = []

    /// Limits recursion, so deeply nested input fails instead of overflowing the stack.
    private static let maxDepth = 256

    init(_ text: String) {
        bytes = Array(text.utf8)
    }

    mutating func run() throws -> String {
        try value(depth: 0)
        skipSpaces()
        guard index == bytes.count else { throw Converter.Failure.invalidJSON }
        return String(decoding: output, as: UTF8.self)
    }

    private var current: UInt8? {
        index < bytes.count ? bytes[index] : nil
    }

    private mutating func skipSpaces() {
        while let byte = current, byte == 0x20 || byte == 0x09 || byte == 0x0A || byte == 0x0D {
            index += 1
        }
    }

    private mutating func take(_ character: Unicode.Scalar) -> Bool {
        guard current == UInt8(ascii: character) else { return false }
        output.append(bytes[index])
        index += 1
        return true
    }

    private mutating func expect(_ character: Unicode.Scalar) throws {
        guard take(character) else { throw Converter.Failure.invalidJSON }
    }

    private mutating func newLine(depth: Int) {
        output.append(UInt8(ascii: "\n"))
        output.append(contentsOf: repeatElement(UInt8(ascii: " "), count: depth * 2))
    }

    private mutating func value(depth: Int) throws {
        guard depth <= Self.maxDepth else { throw Converter.Failure.invalidJSON }
        skipSpaces()
        switch current {
        case UInt8(ascii: "{"): try container(open: "{", close: "}", depth: depth)
        case UInt8(ascii: "["): try container(open: "[", close: "]", depth: depth)
        case UInt8(ascii: "\""): try string()
        case UInt8(ascii: "t"): try literal("true")
        case UInt8(ascii: "f"): try literal("false")
        case UInt8(ascii: "n"): try literal("null")
        default: try number()
        }
    }

    private mutating func container(open: Unicode.Scalar, close: Unicode.Scalar, depth: Int) throws {
        try expect(open)
        skipSpaces()
        if take(close) { return }
        repeat {
            newLine(depth: depth + 1)
            if open == "{" {
                skipSpaces()
                try string()
                skipSpaces()
                try expect(":")
                output.append(UInt8(ascii: " "))
            }
            try value(depth: depth + 1)
            skipSpaces()
        } while take(",")
        newLine(depth: depth)
        try expect(close)
    }

    private mutating func literal(_ word: String) throws {
        for character in word.unicodeScalars {
            try expect(character)
        }
    }

    private mutating func string() throws {
        try expect("\"")
        while let byte = current {
            if take("\"") { return }
            guard byte >= 0x20 else { break }
            if take("\\") {
                try escape()
            } else {
                output.append(byte)
                index += 1
            }
        }
        throw Converter.Failure.invalidJSON
    }

    private mutating func escape() throws {
        if take("u") {
            for _ in 0..<4 {
                guard let byte = current, Unicode.Scalar(byte).properties.isASCIIHexDigit else {
                    throw Converter.Failure.invalidJSON
                }
                output.append(byte)
                index += 1
            }
            return
        }
        guard ["\"", "\\", "/", "b", "f", "n", "r", "t"].contains(where: { take($0) }) else {
            throw Converter.Failure.invalidJSON
        }
    }

    private mutating func number() throws {
        _ = take("-")
        if !take("0") {
            try digits()
        }
        if take(".") {
            try digits()
        }
        if take("e") || take("E") {
            if !take("+") {
                _ = take("-")
            }
            try digits()
        }
    }

    private mutating func digits() throws {
        var count = 0
        while let byte = current, (UInt8(ascii: "0")...UInt8(ascii: "9")).contains(byte) {
            output.append(byte)
            index += 1
            count += 1
        }
        guard count > 0 else { throw Converter.Failure.invalidJSON }
    }
}
