import AppKit
import DevKit
import Notices

enum DevSection: String, CaseIterable { case ports, github, projects, converter }
enum DevTool: CaseIterable { case json, base64, uuid, date, color }

/// Ports, pull requests, projects and conversions of the Dev tab.
@MainActor
final class DevModel: ObservableObject {
    /// Program ("lsof", "git" or "gh"), arguments and folder. Gives what it wrote, or nil if it could not run.
    typealias Runner = @Sendable (String, [String], URL?) async -> Data?
    struct Project: Equatable { let folder: URL; let status: ProjectStatus }
    struct Request: Equatable { let project: String; let pullRequest: PullRequest }

    private enum Key {
        static let section = "dev.section"
        static let folders = "dev.folders"
    }

    private let context: FeatureContext
    private let run: Runner

    @Published var section: DevSection {
        didSet { context.store.set(section.rawValue, forKey: Key.section) }
    }
    /// Chosen by the person.
    @Published private(set) var folders: [URL]
    @Published private(set) var ports: [OpenPort] = []
    /// In the order of `folders`.
    @Published private(set) var projects: [Project] = []
    @Published private(set) var requests: [Request] = []
    @Published var input = ""
    @Published private(set) var output = ""

    /// Why a port could not be read or closed.
    @Published private(set) var portMessage: String?
    @Published private(set) var hasReadPorts = false
    @Published private(set) var hasReadProjects = false
    @Published private(set) var hasReadRequests = false
    @Published private(set) var isGitHubMissing = false
    @Published private(set) var didRequestsFail = false
    /// A process that was asked to leave and still had its port.
    private var lingering: OpenPort?

    /// Pull requests of each project, by folder path. A missing entry was never read.
    private var known: [String: [PullRequest]] = [:]

    private var isStarted = false
    private var timer: Timer?
    private var observer: NSObjectProtocol?

    // A slow reading never replaces the result of one that started after it.
    private var portReading = Reading()
    private var projectReading = Reading()
    private var requestReading = Reading()

    init(context: FeatureContext, run: @escaping Runner = DevModel.runProgram) {
        self.context = context
        self.run = run
        section = context.store.string(forKey: Key.section).flatMap(DevSection.init) ?? .ports
        folders = (context.store.stringArray(forKey: Key.folders) ?? [])
            .map { URL(fileURLWithPath: $0, isDirectory: true) }
    }

    func start() {
        guard !isStarted else { return }
        isStarted = true
        // The switches of the settings are saved in the store, so its changes turn the watch on and off.
        observer = NotificationCenter.default.addObserver(
            forName: UserDefaults.didChangeNotification, object: context.store, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.updateWatch() }
        }
        updateWatch()
    }

    func setFolders(_ folders: [URL]) {
        var seen = Set<String>()
        let unique = folders.filter { seen.insert($0.path).inserted }
        self.folders = unique
        context.store.set(unique.map(\.path), forKey: Key.folders)

        known = known.filter { seen.contains($0.key) }
        projects.removeAll { !seen.contains($0.folder.path) }
        publishRequests()
        updateWatch()
        if timer != nil {
            Task { await refreshRequests() }
        }
    }

    // MARK: - Ports

    func refreshPorts() async {
        let ticket = portReading.begin()
        let found = await readPorts()
        guard portReading.accept(ticket) else { return }
        hasReadPorts = true
        if let found {
            ports = found
            if portMessage == Self.unreadablePorts { portMessage = nil }
            if let port = lingering, !found.contains(port) {
                lingering = nil
                portMessage = nil
            }
        } else {
            portMessage = Self.unreadablePorts
        }
    }

    func open(_ port: OpenPort) {
        guard let url = URL(string: "http://localhost:\(port.port)") else { return }
        NSWorkspace.shared.open(url)
    }

    /// Sends SIGTERM, only after a new reading shows that the same process still uses the port.
    func close(_ port: OpenPort) async {
        portMessage = nil
        lingering = nil
        guard let found = await readPorts() else {
            portMessage = "Não deu para conferir a porta \(port.port), então nada foi encerrado."
            return
        }
        guard found.contains(port) else {
            portMessage = "\(port.process) já não usa a porta \(port.port)."
            await refreshPorts()
            return
        }
        // 0, 1 and negative numbers would reach the system or whole groups of processes.
        guard port.pid > 1, port.pid != ProcessInfo.processInfo.processIdentifier else {
            portMessage = "O Palma não encerra esse processo."
            return
        }
        if kill(port.pid, SIGTERM) != 0 {
            portMessage = errno == EPERM
                ? "Sem permissão para encerrar \(port.process)."
                : "Não deu para encerrar \(port.process)."
            return
        }
        // Gives the process a moment to leave before reading again.
        try? await Task.sleep(for: .milliseconds(500))
        await refreshPorts()
        // A failed reading has its own message, and says nothing about the process.
        if portMessage == nil, ports.contains(port) {
            lingering = port
            portMessage = "\(port.process) recebeu o pedido, mas ainda usa a porta \(port.port)."
        }
    }

    private static let unreadablePorts = "Não deu para ler as portas."

    private func readPorts() async -> [OpenPort]? {
        let data = await run("lsof", ["-nP", "-iTCP", "-sTCP:LISTEN", "-FpcnT"], nil)
        return data.map { PortList.parse(lsof: String(decoding: $0, as: UTF8.self)) }
    }

    // MARK: - Projects

    func refreshProjects() async {
        let ticket = projectReading.begin()
        let answers = await readFolders("git", ["status", "--porcelain=v2", "--branch"])
        guard projectReading.accept(ticket) else { return }
        hasReadProjects = true
        projects = folders.compactMap { folder in
            guard let data = answers[folder.path] ?? nil else { return nil }
            let status = ProjectStatus.parse(String(decoding: data, as: UTF8.self))
            // A folder outside git writes nothing here.
            return status.branch.isEmpty ? nil : Project(folder: folder, status: status)
        }
    }

    // MARK: - GitHub

    func refreshRequests() async {
        let ticket = requestReading.begin()
        let answers = await readFolders(
            "gh", ["pr", "list", "--json", "number,title,url,isDraft,reviewDecision,statusCheckRollup"])
        guard requestReading.accept(ticket) else { return }
        hasReadRequests = true

        var news: [(project: String, request: PullRequest)] = []
        var failures = 0, silent = 0
        for folder in folders {
            guard let answer = answers[folder.path] else { continue }
            guard let data = answer, let found = try? PullRequest.parse(gh: data) else {
                failures += 1
                if answer == nil { silent += 1 }
                continue
            }
            if let old = known[folder.path] {
                news += PullRequest.news(from: old, to: found).map { (folder.lastPathComponent, $0) }
            }
            known[folder.path] = found
        }
        didRequestsFail = failures > 0
        isGitHubMissing = silent > 0 && silent == answers.count && Self.path(of: "gh") == nil
        publishRequests()
        news.forEach { post($0.request, of: $0.project) }
    }

    func open(_ request: PullRequest) {
        guard let url = URL(string: request.url), url.scheme == "https" else { return }
        NSWorkspace.shared.open(url)
    }

    private func publishRequests() {
        requests = folders.flatMap { folder in
            (known[folder.path] ?? []).map { Request(project: folder.lastPathComponent, pullRequest: $0) }
        }
    }

    private func post(_ request: PullRequest, of project: String) {
        let title = request.state == .failing ? "Testes quebraram" : "Pronto para mesclar"
        let notice = Notice(id: "github-\(request.url)", source: "github", title: title,
                            detail: "\(project), PR \(request.number)", actions: ["Ver"])
        context.notices.post(notice) { [weak self] _ in
            guard let self else { return }
            section = .github
            context.openTab(.dev)
        }
    }

    /// Reads in the background only while there is something to warn about.
    private func updateWatch() {
        let isWanted = isStarted && !folders.isEmpty
            && context.preferences.visibleTabs.contains(.dev)
            && context.preferences.isOn(.noticeGitHub)
        guard isWanted else {
            timer?.invalidate()
            timer = nil
            return
        }
        guard timer == nil else { return }
        let timer = Timer(timeInterval: 300, repeats: true) { [weak self] _ in
            Task { @MainActor in await self?.refreshRequests() }
        }
        timer.tolerance = 30
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        Task { await refreshRequests() }
    }

    // MARK: - Converter

    func convert(_ tool: DevTool) {
        switch tool {
        case .json:
            output = (try? Converter.json(input)) ?? "Isso não é um JSON válido."
        case .base64:
            output = Converter.base64(input)
        case .uuid:
            output = Converter.uuid()
        case .date:
            output = (try? Converter.date(input, zone: .current)) ?? "Escreva uma data ou um número de segundos."
        case .color:
            output = (try? Converter.color(input)) ?? "Escreva uma cor como #ff9a76."
        }
    }

    func copyOutput() {
        guard !output.isEmpty else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(output, forType: .string)
    }

    // MARK: - Programs

    /// Runs a program in every folder at once. The answers are keyed by folder path.
    private func readFolders(_ program: String, _ arguments: [String]) async -> [String: Data?] {
        let run = run
        return await withTaskGroup(of: (String, Data?).self) { group in
            for folder in folders {
                group.addTask { (folder.path, await run(program, arguments, folder)) }
            }
            var answers: [String: Data?] = [:]
            for await (path, data) in group {
                answers.updateValue(data, forKey: path)
            }
            return answers
        }
    }

    nonisolated private static func path(of program: String) -> String? {
        let candidates: [String]
        switch program {
        case "lsof": candidates = ["/usr/sbin/lsof"]
        case "git": candidates = ["/usr/bin/git"]
        case "gh": candidates = ["/opt/homebrew/bin/gh", "/usr/local/bin/gh", "/usr/bin/gh"]
        default: return nil
        }
        return candidates.first { FileManager.default.isExecutableFile(atPath: $0) }
    }

    /// Runs one of the three programs, without a shell, for at most 15 seconds.
    @Sendable nonisolated static func runProgram(_ program: String, _ arguments: [String], _ folder: URL?) async -> Data? {
        guard let path = path(of: program) else { return nil }
        return await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .utility).async {
                continuation.resume(returning: output(of: path, arguments, in: folder, limit: 15))
            }
        }
    }

    /// Blocks its thread. A non-zero exit still gives what was written; running out of time gives nil.
    nonisolated private static func output(of path: String, _ arguments: [String], in folder: URL?,
                                           limit: TimeInterval) -> Data? {
        let process = Process()
        let pipe = Pipe()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = arguments
        process.currentDirectoryURL = folder
        process.environment = ProcessInfo.processInfo.environment
            .merging(["GIT_OPTIONAL_LOCKS": "0", "GH_PROMPT_DISABLED": "1"]) { _, new in new }
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        do { try process.run() } catch { return nil }

        let deadline = DispatchTime.now() + limit
        let stop = DispatchWorkItem { kill(process.processIdentifier, SIGKILL) }
        DispatchQueue.global().asyncAfter(deadline: deadline, execute: stop)

        // Reads while the program runs, so a full pipe never stalls it. `poll` keeps the limit
        // even if a child of the program holds the pipe open.
        var collected = Data()
        var buffer = [UInt8](repeating: 0, count: 65_536)
        var descriptor = pollfd(fd: pipe.fileHandleForReading.fileDescriptor, events: Int16(POLLIN), revents: 0)
        var didFinish = false
        while true {
            let now = DispatchTime.now()
            guard now < deadline else { break }
            let milliseconds = Int32((deadline.uptimeNanoseconds - now.uptimeNanoseconds) / 1_000_000) + 1
            let ready = poll(&descriptor, 1, milliseconds)
            if ready < 0 && errno == EINTR { continue }
            guard ready > 0 else { break }
            let count = read(descriptor.fd, &buffer, buffer.count)
            if count < 0 && errno == EINTR { continue }
            guard count > 0 else {
                didFinish = count == 0
                break
            }
            collected.append(contentsOf: buffer[0..<count])
        }
        if !didFinish {
            kill(process.processIdentifier, SIGKILL)
        }
        process.waitUntilExit()
        stop.cancel()
        return didFinish && process.terminationReason == .exit ? collected : nil
    }
}

/// Numbers the readings, so that only newer results are kept.
private struct Reading {
    private var started = 0
    private var accepted = 0

    mutating func begin() -> Int {
        started += 1
        return started
    }

    mutating func accept(_ ticket: Int) -> Bool {
        guard ticket > accepted else { return false }
        accepted = ticket
        return true
    }
}
