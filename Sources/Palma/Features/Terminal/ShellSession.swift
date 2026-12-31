import AppKit
// Only this file uses the library: its `Color` clashes with the one of SwiftUI.
import SwiftTerm

/// The shell of the person, in a SwiftTerm view.
@MainActor
final class ShellSession: TerminalSession {
    private let terminal = ShellView(frame: CGRect(x: 0, y: 0, width: 658, height: 170))
    private var hasExited = false
    private var isStopped = false

    var view: NSView { terminal }

    var onEnd: () -> Void = {} {
        didSet { if hasExited { onEnd() } }
    }

    init(shell: String = ShellSession.userShell, arguments: [String] = ["-l"],
         folder: URL = FileManager.default.homeDirectoryForCurrentUser) {
        terminal.configure()
        terminal.onExit = { [weak self] in self?.exited() }
        // This version of the library has no option for the folder, so `sh` goes there
        // and then becomes the program, keeping the same process.
        let enter = "cd -- \"$0\" 2>/dev/null; exec \"$@\""
        terminal.startProcess(executable: "/bin/sh",
                              args: ["-c", enter, folder.path, shell] + arguments,
                              environment: Self.environment(shell: shell))
        // The program could not even be created.
        if (terminal.localProcess?.shellPid ?? 0) <= 0 { hasExited = true }
    }

    /// What is on screen, line by line.
    var text: String { terminal.screenText }

    func send(_ text: String) {
        terminal.send(txt: text)
    }

    func clear() {
        // What is above goes here. The program draws its own line again.
        terminal.feed(text: "\u{1b}[3J")
        send("\u{0c}")
    }

    func stop() {
        guard !isStopped, !hasExited else { return }
        isStopped = true
        guard let process = terminal.localProcess, process.shellPid > 0 else { return }
        let shell = process.shellPid
        // What a shell receives when its window closes. Interactive ones ignore SIGTERM.
        let foreground = process.childfd >= 0 ? tcgetpgrp(process.childfd) : -1
        if foreground > 0, foreground != shell { kill(-foreground, SIGHUP) }
        kill(-shell, SIGHUP)
        // A short wait, so the shell can save its history. Never a blocking one.
        var status: Int32 = 0
        for _ in 0..<20 {
            if waitpid(shell, &status, WNOHANG) != 0 { return }
            usleep(10_000)
        }
        kill(-shell, SIGKILL)
        waitpid(shell, &status, WNOHANG)
    }

    private func exited() {
        guard !isStopped, !hasExited else { return }
        hasExited = true
        onEnd()
    }

    // MARK: The account of the person

    /// Not isolated, because it is the default value of an argument.
    nonisolated static var userShell: String {
        if let entry = getpwuid(getuid()), let shell = entry.pointee.pw_shell {
            let path = String(cString: shell)
            if FileManager.default.isExecutableFile(atPath: path) { return path }
        }
        return "/bin/zsh"
    }

    /// An app opened by the Finder has little to pass on. The login shell builds the `PATH`.
    private static func environment(shell: String) -> [String] {
        let inherited = ProcessInfo.processInfo.environment
        var values = [
            "TERM": "xterm-256color",
            "COLORTERM": "truecolor",
            "LANG": language(inherited["LANG"]),
            "HOME": FileManager.default.homeDirectoryForCurrentUser.path,
            "SHELL": shell,
            "USER": NSUserName(),
            "LOGNAME": NSUserName(),
        ]
        values["TMPDIR"] = inherited["TMPDIR"]
        values["SSH_AUTH_SOCK"] = inherited["SSH_AUTH_SOCK"]
        return values.map { "\($0.key)=\($0.value)" }
    }

    private static func language(_ inherited: String?) -> String {
        if let inherited, inherited.uppercased().hasSuffix("UTF-8") { return inherited }
        let locale = Locale.current
        let language = locale.language.languageCode?.identifier ?? "en"
        let region = locale.region?.identifier ?? "US"
        let own = "\(language)_\(region).UTF-8"
        // Not every pair of language and region exists as a locale of the system.
        return FileManager.default.fileExists(atPath: "/usr/share/locale/\(own)") ? own : "en_US.UTF-8"
    }
}

private final class ShellView: LocalProcessTerminalView {
    var onExit: () -> Void = {}

    /// The library keeps the process to itself, and ending it needs its number.
    var localProcess: LocalProcess? {
        Mirror(reflecting: self).superclassMirror?.children
            .first { $0.label == "process" }?.value as? LocalProcess
    }

    var screenText: String {
        let screen = getTerminal()
        return (0..<screen.rows)
            .map { screen.getLine(row: $0)?.translateToString(trimRight: true) ?? "" }
            .joined(separator: "\n")
            .replacingOccurrences(of: "\0", with: " ")
    }

    func configure() {
        // The library also draws the lines above and below, over the rest of the notch.
        clipsToBounds = true
        // Nothing of the terminal goes to the logs.
        getTerminal().silentLog = true
        appearance = NSAppearance(named: .darkAqua)
        let background = NSColor(srgbRed: 0x0e / 255, green: 0x0e / 255, blue: 0x10 / 255, alpha: 1)
        nativeBackgroundColor = background
        nativeForegroundColor = NSColor(srgbRed: 0xd6 / 255, green: 0xd6 / 255, blue: 0xda / 255, alpha: 1)
        layer?.backgroundColor = background.cgColor
        caretColor = .white
        font = .monospacedSystemFont(ofSize: 13, weight: .regular)
        // Setting the font counts the columns without the scroller. Setting the frame counts them right.
        let size = frame
        frame = size
        if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            getTerminal().setCursorStyle(.steadyBlock)
        }
    }

    override func processTerminated(_ source: LocalProcess, exitCode: Int32?) {
        onExit()
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    /// The app has no Edit menu in front, so the shortcuts are answered here.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard window?.firstResponder === self,
              event.modifierFlags.intersection([.command, .shift, .option, .control]) == .command else {
            return super.performKeyEquivalent(with: event)
        }
        switch event.charactersIgnoringModifiers?.lowercased() {
        case "c":
            // With nothing selected, copying would empty the clipboard.
            let item = NSMenuItem(title: "", action: #selector(copy(_:)), keyEquivalent: "")
            if validateUserInterfaceItem(item) { copy(self) }
        case "v":
            paste(self)
        case "a":
            selectAll(nil)
        default:
            return super.performKeyEquivalent(with: event)
        }
        return true
    }

    override func isAccessibilityElement() -> Bool { true }
    override func accessibilityRole() -> NSAccessibility.Role? { .textArea }
    override func accessibilityLabel() -> String? { "Terminal" }
    override func accessibilityValue() -> Any? { screenText }
}
