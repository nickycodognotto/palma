import Foundation
import Testing
@testable import Palma

@MainActor private func makeContext() throws -> FeatureContext {
    let name = "palma-test-\(UUID().uuidString)"
    // A space, as in "Application Support".
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(name + "/com espaco")
    let home = FileManager.default.temporaryDirectory.appendingPathComponent(name + "/home")
    for url in [folder, home] { try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true) }
    return FeatureContext(folder: folder, store: UserDefaults(suiteName: name)!, uptime: { 0 }, home: home)
}

@MainActor @Test func saysWhatFinished() throws {
    func notice(_ text: String, _ seconds: Double, _ status: Int) throws -> [String]? {
        let context = try makeContext()
        LongCommandModel(context: context, helperPath: "/tmp/palma").receive(text: text, seconds: seconds, status: status)
        return context.notices.current.map { [$0.source, $0.title, $0.detail] }
    }
    #expect(try notice("npm run build\n", 134, 0) == ["longCommand", "Comando terminou", "npm run build, 2 min 14 s"])
    #expect(try notice("swift test", 45.4, 1) == ["longCommand", "Comando falhou", "swift test, 45 s"])
    #expect(try notice("make", 3900, 0) == ["longCommand", "Comando terminou", "make, 1 h 5 min"])
    // Stopped by the person, with Control+C.
    #expect(try notice("npm run dev", 600, 130) == nil)
    #expect(try notice("  ", 600, 0) == nil)
}

@MainActor @Test func installingAndRemovingGivesBackTheSameFile() throws {
    for original in ["export A=1\n", "export A=1", ""] {
        let context = try makeContext()
        let zshrc = context.home.appendingPathComponent(".zshrc")
        // Not valid UTF-8: the bytes must survive.
        let bytes = (original.isEmpty ? Data() : Data([0x23, 0xE9, 0x0A])) + Data(original.utf8)
        try bytes.write(to: zshrc)
        let model = LongCommandModel(context: context, helperPath: "/tmp/palma")
        #expect(!model.isInstalled)
        try model.install()
        try model.install()
        #expect(model.isInstalled)
        #expect(LongCommandModel(context: context, helperPath: "/tmp/palma").isInstalled)
        let after = try Data(contentsOf: zshrc)
        #expect(after.starts(with: bytes))
        let text = String(decoding: after, as: UTF8.self)
        #expect(text.components(separatedBy: "# >>> palma >>>").count == 2)
        #expect(text.contains("# <<< palma <<<"))
        try model.remove()
        #expect(!model.isInstalled)
        #expect(try Data(contentsOf: zshrc) == bytes)
        #expect(!FileManager.default.fileExists(atPath: context.folder.appendingPathComponent("palma.zsh").path))
    }
}

@MainActor @Test func nothingIsWrittenBeforeTheButton() throws {
    let context = try makeContext()
    _ = LongCommandModel(context: context, helperPath: "/tmp/palma")
    #expect(try FileManager.default.contentsOfDirectory(atPath: context.home.path).isEmpty)
}

/// Runs the installed script in a zsh without the files of the person, as if `command` had taken `seconds`.
@MainActor private func report(_ command: String, seconds: Int) throws -> String? {
    let context = try makeContext()
    let output = context.home.appendingPathComponent("saida")
    let helper = context.home.appendingPathComponent("palma falso")
    let script = "#!/bin/sh\n{ echo \"$@\"; cat; } > '\(output.path).tmp'\nmv '\(output.path).tmp' '\(output.path)'\n"
    try Data(script.utf8).write(to: helper)
    try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: helper.path)
    try LongCommandModel(context: context, helperPath: helper.path).install()

    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/bin/zsh")
    process.environment = ["HOME": context.home.path, "ZDOTDIR": context.home.path, "PATH": "/usr/bin:/bin"]
    process.arguments = ["-f", "-c", """
        source "$HOME/.zshrc"
        _palma_preexec "$1"
        _palma_started=$(( EPOCHREALTIME - $2 ))
        (exit 1)
        _palma_precmd
        _palma_precmd
        """, "zsh", command, String(seconds)]
    try process.run()
    process.waitUntilExit()
    #expect(process.terminationStatus == 0)
    let end = Date().addingTimeInterval(2)
    while !FileManager.default.fileExists(atPath: output.path) && Date() < end { usleep(20_000) }
    return try? String(contentsOf: output, encoding: .utf8)
}

@MainActor @Test func theShellReportsOnlyLongCommands() throws {
    #expect(try report("npm run build", seconds: 134) == "command-finished --seconds 134 --status 1\nnpm run build")
    #expect(try report("npm run build", seconds: 10) == nil)
}

@MainActor @Test func interactiveProgramsAreIgnored() throws {
    #expect(try report("vim notas.md", seconds: 134) == nil)
    #expect(try report("claude", seconds: 134) == nil)
}
