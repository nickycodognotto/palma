import AppKit

struct SoundApp: Identifiable, Equatable {
    /// The bundle id.
    let id: String
    let name: String
}

/// Changes the volume of other apps. The tests replace it.
@MainActor
protocol AppMixer: AnyObject {
    /// The list of apps changed.
    var onChange: () -> Void { get set }
    /// macOS is not delivering the sound.
    var onBlocked: () -> Void { get set }
    var apps: [SoundApp] { get }
    /// macOS asks for the permission here.
    func begin() async throws
    /// From 0 to 1. 1 gives the normal sound back.
    func setGain(_ gain: Double, for id: String)
    /// Undoes everything.
    func end()
}

/// Volume and mute of each app. Off until the person turns it on.
@MainActor
final class SoundModel: ObservableObject {
    struct Row: Identifiable, Equatable {
        let id: String
        let name: String
        /// From 0 to 100.
        var volume: Double
        var isMuted: Bool
    }

    private struct Choice: Equatable {
        var volume: Double = 100
        var isMuted = false
        var gain: Double { isMuted ? 0 : volume / 100 }
    }

    @Published private(set) var isOn: Bool
    @Published private(set) var isBlocked = false
    /// By name.
    @Published private(set) var rows: [Row] = []

    private static let enabledKey = "sound.enabled"
    private static let volumesKey = "sound.volumes"

    private let context: FeatureContext
    private let makeMixer: @MainActor () -> AppMixer
    private var mixer: AppMixer?
    private var choices: [String: Choice]
    /// What the mixer was told. An app that is not here is at its normal volume.
    private var applied: [String: Double] = [:]
    private var quitObserver: NSObjectProtocol?

    init(context: FeatureContext, makeMixer: (@MainActor () -> AppMixer)? = nil) {
        self.context = context
        self.makeMixer = makeMixer ?? { [store = context.store] in ProcessTapMixer(store: store) }
        isOn = context.store.bool(forKey: Self.enabledKey)
        let saved = context.store.dictionary(forKey: Self.volumesKey) as? [String: [String: Double]] ?? [:]
        choices = saved.mapValues {
            Choice(volume: min(max($0["volume"] ?? 100, 0), 100), isMuted: $0["muted"] == 1)
        }
    }

    deinit {
        if let quitObserver { NotificationCenter.default.removeObserver(quitObserver) }
    }

    /// Turns it on again if it was on.
    func start() {
        guard isOn, mixer == nil else { return }
        Task { await setOn(true) }
    }

    func setOn(_ on: Bool) async {
        guard on else {
            turnOff()
            return
        }
        guard mixer == nil else { return }
        let mixer = makeMixer()
        self.mixer = mixer
        isBlocked = false
        save(isOn: true)
        observeQuit()
        // What an older mixer still reports is ignored.
        mixer.onChange = { [weak self, weak mixer] in
            guard let self, let mixer, self.mixer === mixer else { return }
            self.refresh()
        }
        mixer.onBlocked = { [weak self, weak mixer] in
            guard let self, let mixer, self.mixer === mixer else { return }
            self.block()
        }
        do {
            try await mixer.begin()
        } catch {
            if self.mixer === mixer { block() }
            return
        }
        // Turned off while macOS was answering.
        guard self.mixer === mixer else {
            mixer.end()
            return
        }
        refresh()
    }

    func setVolume(_ volume: Double, for id: String) {
        change(id) { $0.volume = min(max(volume, 0), 100) }
    }

    func setMuted(_ muted: Bool, for id: String) {
        change(id) { $0.isMuted = muted }
    }

    private func change(_ id: String, _ edit: (inout Choice) -> Void) {
        guard let index = rows.firstIndex(where: { $0.id == id }) else { return }
        var choice = choices[id] ?? Choice()
        edit(&choice)
        guard choice != choices[id] ?? Choice() else { return }
        choices[id] = choice
        rows[index].volume = choice.volume
        rows[index].isMuted = choice.isMuted
        context.store.set(choices.mapValues { ["volume": $0.volume, "muted": $0.isMuted ? 1 : 0] },
                          forKey: Self.volumesKey)
        apply(id)
    }

    private func refresh() {
        guard let mixer else { return }
        let apps = mixer.apps.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        rows = apps.map { app in
            let choice = choices[app.id] ?? Choice()
            return Row(id: app.id, name: app.name, volume: choice.volume, isMuted: choice.isMuted)
        }
        // An app that closed gets its volume again when it comes back.
        let present = Set(apps.map(\.id))
        applied = applied.filter { present.contains($0.key) }
        for app in apps { apply(app.id) }
    }

    private func apply(_ id: String) {
        let gain = choices[id]?.gain ?? 1
        guard let mixer, gain != applied[id] ?? 1 else { return }
        applied[id] = gain
        mixer.setGain(gain, for: id)
    }

    private func turnOff() {
        save(isOn: false)
        isBlocked = false
        release()
    }

    private func block() {
        save(isOn: false)
        release()
        isBlocked = true
    }

    private func release() {
        let old = mixer
        mixer = nil
        applied = [:]
        rows = []
        old?.end()
    }

    private func save(isOn: Bool) {
        self.isOn = isOn
        context.store.set(isOn, forKey: Self.enabledKey)
    }

    private func observeQuit() {
        guard quitObserver == nil else { return }
        quitObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification, object: nil, queue: .main
        ) { [weak self] _ in
            // The switch stays as it is, for the next launch.
            MainActor.assumeIsolated { self?.mixer?.end() }
        }
    }
}
