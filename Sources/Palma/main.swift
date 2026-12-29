import AppKit

// Top-level code runs on the main thread, but Swift 5 mode does not say so.
MainActor.assumeIsolated {
    let arguments = CommandLine.arguments
    if let flag = arguments.firstIndex(of: "--render") {
        guard arguments.indices.contains(flag + 1) else {
            FileHandle.standardError.write(Data("uso: Palma --render <pasta>\n".utf8))
            exit(64)
        }
        do {
            try Renderer.render(into: URL(fileURLWithPath: arguments[flag + 1], isDirectory: true))
            exit(0)
        } catch {
            FileHandle.standardError.write(Data("Não foi possível desenhar: \(error.localizedDescription)\n".utf8))
            exit(1)
        }
    }

    // The application keeps its delegate weakly; `run` never returns, so this local lives on.
    let application = NSApplication.shared
    let delegate = AppDelegate()
    application.delegate = delegate
    application.setActivationPolicy(.accessory)
    withExtendedLifetime(delegate) { application.run() }
}
