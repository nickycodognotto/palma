import AppKit
import LocalLink

// Top-level code runs on the main thread, but Swift 5 mode does not say so.
MainActor.assumeIsolated {
    let arguments = CommandLine.arguments

    // First of all: the `palma` command must not open anything, and its options start with "--" too.
    let socket = AgentsModel.socketPath(in: FeatureContext.defaultFolder)
    if let code = CommandLineClient.run(Array(arguments.dropFirst()),
                                        input: { (try? FileHandle.standardInput.readToEnd()) ?? Data() },
                                        send: { try Client.send($0, to: socket) },
                                        request: { try Client.request($0, to: socket, timeout: $1) },
                                        output: { try? FileHandle.standardOutput.write(contentsOf: $0) }) {
        exit(code)
    }

    let renderers = ["--render": Renderer.render, "--render-lock": LockRenderer.render]
    if let flag = arguments.firstIndex(where: { renderers[$0] != nil }), let render = renderers[arguments[flag]] {
        guard arguments.indices.contains(flag + 1) else {
            FileHandle.standardError.write(Data("uso: Palma \(arguments[flag]) <pasta>\n".utf8))
            exit(64)
        }
        do {
            try render(URL(fileURLWithPath: arguments[flag + 1], isDirectory: true))
            exit(0)
        } catch {
            FileHandle.standardError.write(Data("Não foi possível desenhar: \(error.localizedDescription)\n".utf8))
            exit(1)
        }
    }

    // Opening the app instead would leave a script waiting forever.
    if let unknown = arguments.dropFirst().first(where: { $0.hasPrefix("--") }) {
        FileHandle.standardError.write(Data("Palma não conhece a opção \(unknown)\n".utf8))
        exit(64)
    }

    // The application keeps its delegate weakly; `run` never returns, so this local lives on.
    let application = NSApplication.shared
    let delegate = AppDelegate()
    application.delegate = delegate
    application.setActivationPolicy(.accessory)
    withExtendedLifetime(delegate) { application.run() }
}
