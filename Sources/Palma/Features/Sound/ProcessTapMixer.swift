import AppKit
import CoreAudio

/// The mixer of Core Audio, with the process taps of macOS 14.4.
///
/// Only an app below 100% or muted gets a tap. The tap silences the original and a private
/// aggregate device, made of the tap and the current output, plays the copy times the gain.
/// The sound only passes through memory: it is never recorded, saved or sent.
@MainActor
final class ProcessTapMixer: AppMixer {
    var onChange: () -> Void = {}
    var onBlocked: () -> Void = {}
    private(set) var apps: [SoundApp] = []

    private var engine: TapEngine?
    private var closeObserver: NSObjectProtocol?
    private var openObserver: NSObjectProtocol?
    private let store: UserDefaults
    private static let playedKey = "sound.played"
    /// The apps heard at least once, by their bundle ids.
    private var played: Set<String>
    private var quitObserver: NSObjectProtocol?

    init(store: UserDefaults) {
        self.store = store
        played = Set(store.stringArray(forKey: Self.playedKey) ?? [])
        // Waits, so nothing is left behind when the app quits. After `end()` there is no
        // engine, and the wait is for the undoing that is already on the queue.
        quitObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                let engine = self?.engine
                TapEngine.sharedQueue.sync { engine?.stop() }
            }
        }
    }

    deinit {
        if let quitObserver { NotificationCenter.default.removeObserver(quitObserver) }
    }

    func begin() async throws {
        end()
        let engine = TapEngine()
        self.engine = engine
        engine.onApps = { [weak self, weak engine] apps in
            DispatchQueue.main.async {
                guard let self, self.engine === engine else { return }
                self.apps = apps
                self.onChange()
            }
        }
        engine.onBlocked = { [weak self, weak engine] in
            DispatchQueue.main.async {
                guard let self, self.engine === engine else { return }
                self.onBlocked()
            }
        }
        engine.onPlayed = { [weak self] id in
            DispatchQueue.main.async { self?.remember(id) }
        }
        observe(engine)
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            engine.queue.async {
                continuation.resume(with: Result { try engine.start() })
            }
        }
        readOpenApps()
    }

    func setGain(_ gain: Double, for id: String) {
        guard let engine else { return }
        engine.queue.async { engine.setGain(Float(gain), for: id) }
    }

    func end() {
        if let closeObserver { NSWorkspace.shared.notificationCenter.removeObserver(closeObserver) }
        closeObserver = nil
        if let openObserver { NSWorkspace.shared.notificationCenter.removeObserver(openObserver) }
        openObserver = nil
        apps = []
        guard let engine else { return }
        self.engine = nil
        engine.queue.async { engine.stop() }
    }

    private func remember(_ id: String) {
        guard played.insert(id).inserted else { return }
        store.set(played.sorted(), forKey: Self.playedKey)
    }

    private func readOpenApps() {
        guard let engine else { return }
        let open = SoundApps.open(played: played)
        engine.queue.async { engine.setOpenApps(open) }
    }

    private func observe(_ engine: TapEngine) {
        openObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didLaunchApplicationNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.readOpenApps() }
        }
        closeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didTerminateApplicationNotification, object: nil, queue: nil
        ) { note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            guard let pid = app?.processIdentifier else { return }
            engine.queue.async { engine.appClosed(pid: pid) }
        }
    }
}
