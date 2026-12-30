import AppKit
import Notices
import Power

/// Keeps the Mac awake with one `caffeinate` at a time. The coffee never comes back by itself.
@MainActor
final class CoffeeModel: ObservableObject {
    /// Abre o caffeinate com os argumentos e devolve como encerrá-lo.
    typealias Launcher = ([String]) -> (() -> Void)

    private static let displayKey = "coffee.displayMaySleep"
    private static let noticeID = "coffee.ended"

    /// `nil` when off.
    @Published private(set) var choice: Coffee.Choice?
    /// `nil` without a time limit.
    @Published private(set) var until: Date?
    @Published private(set) var displayMaySleep: Bool
    @Published private(set) var agentsWorking = false

    private let context: FeatureContext
    private let launch: Launcher
    private var stop: (() -> Void)?
    private var pending: DispatchWorkItem?
    private var wakeObserver: NSObjectProtocol?

    init(context: FeatureContext, launch: @escaping Launcher = CoffeeModel.launchCaffeinate) {
        self.context = context
        self.launch = launch
        displayMaySleep = context.store.object(forKey: Self.displayKey) as? Bool ?? true
    }

    nonisolated static func launchCaffeinate(_ arguments: [String]) -> () -> Void {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/caffeinate")
        process.arguments = arguments
        // Terminating a process that never ran raises an exception.
        guard (try? process.run()) != nil else { return {} }
        return { process.terminate() }
    }

    func start() {
        // The wait may be late after the Mac sleeps.
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.check() }
        }
        schedule()
    }

    func choose(_ choice: Coffee.Choice) {
        guard choice != .untilAgentsFinish || agentsWorking else { return }
        context.notices.dismiss(id: Self.noticeID)
        self.choice = choice
        until = choice.seconds.map { context.now().addingTimeInterval(TimeInterval($0)) }
        run(seconds: choice.seconds)
        schedule()
    }

    func turnOff() {
        stop?()
        stop = nil
        choice = nil
        until = nil
        schedule()
    }

    func setDisplayMaySleep(_ value: Bool) {
        guard value != displayMaySleep else { return }
        displayMaySleep = value
        context.store.set(value, forKey: Self.displayKey)
        check()
        guard choice != nil else { return }
        run(seconds: until.map { Int($0.timeIntervalSince(context.now()).rounded(.up)) })
    }

    func agentsWorkingChanged(_ isWorking: Bool) {
        agentsWorking = isWorking
        if !isWorking, choice == .untilAgentsFinish { finish() }
    }

    /// Ends the coffee whose time is over, or waits again for what is left.
    func check() {
        guard let until else { return }
        if context.now() >= until {
            finish()
        } else {
            schedule()
        }
    }

    var statusText: String {
        switch choice {
        case nil: "O Mac dorme normalmente"
        case .noLimit: "Acordado sem limite"
        case .untilAgentsFinish: "Acordado até os agentes terminarem"
        default: "Acordado por mais \(remainingLabel)"
        }
    }

    var remainingLabel: String {
        guard let choice else { return "" }
        if choice == .untilAgentsFinish { return "agentes" }
        guard let until else { return "∞" }
        let minutes = max(0, Int((until.timeIntervalSince(context.now()) / 60).rounded(.up)))
        if minutes < 60 { return "\(minutes) min" }
        return "\(minutes / 60)h" + String(format: "%02d", minutes % 60)
    }

    private func run(seconds: Int?) {
        stop?()
        stop = launch(Coffee.arguments(seconds: seconds, displayMaySleep: displayMaySleep,
                                       pid: ProcessInfo.processInfo.processIdentifier))
    }

    private func finish() {
        turnOff()
        let notice = Notice(id: Self.noticeID, source: "coffee", title: "O café acabou",
                            detail: "O Mac já pode dormir", actions: ["+1 hora", "Ok"])
        context.notices.post(notice) { [weak self] index in
            if index == 0 { self?.choose(.h1) }
        }
    }

    /// One wait until the end, and none without a time limit.
    private func schedule() {
        pending?.cancel()
        pending = nil
        guard let until else { return }
        let work = DispatchWorkItem { [weak self] in
            MainActor.assumeIsolated { self?.check() }
        }
        pending = work
        // Wall clock, which goes on while the Mac sleeps.
        let delay = max(0, until.timeIntervalSince(context.now())) + 0.01
        DispatchQueue.main.asyncAfter(wallDeadline: .now() + delay, execute: work)
    }
}
