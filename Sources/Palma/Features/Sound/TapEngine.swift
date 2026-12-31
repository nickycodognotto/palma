import AppKit
import CoreAudio

/// Keeps the list of open apps with sound and their taps. Everything runs on `queue`,
/// because Core Audio can take long to answer.
final class TapEngine: @unchecked Sendable {
    /// One for all engines, so an old one is undone before the next starts.
    static let sharedQueue = DispatchQueue(label: "app.palma.Palma.sound", qos: .userInitiated)
    var queue: DispatchQueue { Self.sharedQueue }
    var onApps: ([SoundApp]) -> Void = { _ in }
    var onBlocked: () -> Void = {}
    /// This app was heard, so it makes sound.
    var onPlayed: (String) -> Void = { _ in }

    struct OpenApp {
        let id: String
        let name: String
        let pid: pid_t
    }

    private struct App {
        let name: String
        let pid: pid_t
        /// Its audio processes, the helpers included.
        var processes: [AudioObjectID] = []
        var isPlaying = false
    }

    private static let system = AudioObjectID(kAudioObjectSystemObject)
    private static let systemSelectors = [
        kAudioHardwarePropertyProcessObjectList,
        kAudioHardwarePropertyDefaultOutputDevice,
        kAudioHardwarePropertyServiceRestarted,
    ]

    private var isRunning = false
    private var openApps: [OpenApp] = []
    private var apps: [String: App] = [:]
    private var published: [SoundApp] = []
    private var gains: [String: Float] = [:]
    private var chains: [String: TapChain] = [:]
    /// Apps whose sound has arrived. Only these are silenced.
    private var heard: Set<String> = []
    private var silenceChecks: [String: DispatchWorkItem] = [:]
    private var removals: [String: DispatchWorkItem] = [:]
    private var watchedProcesses: Set<AudioObjectID> = []
    private var output: AudioObjectID = 0
    private var permissionProbe: TapChain?
    private var listener: UnsafeMutableRawPointer?

    func start() throws {
        isRunning = true
        do {
            try askPermission()
        } catch {
            stop()
            throw error
        }
        // Never released: a notification still on its way must find it.
        listener = Unmanaged.passRetained(Listener(self)).toOpaque()
        for selector in Self.systemSelectors { listen(Self.system, selector) }
        watchOutput()
        scan()
    }

    func stop() {
        guard isRunning else { return }
        isRunning = false
        for selector in Self.systemSelectors { unlisten(Self.system, selector) }
        for process in watchedProcesses { unlisten(process, kAudioProcessPropertyIsRunningOutput) }
        watchedProcesses = []
        if output != 0 { unlisten(output, kAudioDevicePropertyNominalSampleRate) }
        output = 0
        permissionProbe?.destroy()
        permissionProbe = nil
        for id in Array(chains.keys) { remove(id) }
        for check in silenceChecks.values { check.cancel() }
        silenceChecks = [:]
    }

    func setGain(_ gain: Float, for id: String) {
        guard isRunning else { return }
        gains[id] = min(max(gain, 0), 1)
        reconcile(id)
    }

    /// Open apps that make sound, even if they have not played yet.
    func setOpenApps(_ apps: [OpenApp]) {
        openApps = apps
        scan()
    }

    func appClosed(pid: pid_t) {
        guard isRunning else { return }
        openApps.removeAll { $0.pid == pid }
        for (id, app) in apps where app.pid == pid { forget(id) }
        publish()
    }

    // MARK: - Permission

    /// A tap that silences nothing, only for macOS to ask. Without the permission macOS
    /// gives silence instead of an error, so no app is silenced before its sound arrives.
    private func askPermission() throws {
        let own = Self.processObject(of: getpid())
        let description = CATapDescription(stereoGlobalTapButExcludeProcesses: own.map { [$0] } ?? [])
        let probe = try TapChain(description: description, output: Self.defaultOutput(),
                                 silences: false, gain: 0)
        try probe.setRunning(true)
        permissionProbe = probe
        queue.asyncAfter(deadline: .now() + 1) { [weak self] in
            self?.permissionProbe?.destroy()
            self?.permissionProbe = nil
        }
    }

    // MARK: - Apps

    private func scan() {
        guard isRunning else { return }
        let processes: [AudioObjectID] = Self.array(Self.system, kAudioHardwarePropertyProcessObjectList)
        let current = Set(processes)
        watchedProcesses.formIntersection(current)

        for id in apps.keys {
            apps[id]?.processes = []
            apps[id]?.isPlaying = false
        }
        for process in processes {
            guard let pid: pid_t = Self.value(process, kAudioProcessPropertyPID, 0), pid != getpid(),
                  let owner = Self.owner(of: pid) else { continue }
            if watchedProcesses.insert(process).inserted {
                listen(process, kAudioProcessPropertyIsRunningOutput)
            }
            let isPlaying = (Self.value(process, kAudioProcessPropertyIsRunningOutput, UInt32(0)) ?? 0) != 0
            // An app of the Dock joins when macOS knows its sound. One without a window, such as
            // a menu bar app, only when it plays. Both stay until they close.
            if apps[owner.id] == nil {
                guard isPlaying || owner.isInDock else { continue }
                apps[owner.id] = App(name: owner.name, pid: owner.pid)
            }
            if isPlaying { onPlayed(owner.id) }
            apps[owner.id]?.processes.append(process)
            if isPlaying { apps[owner.id]?.isPlaying = true }
        }
        for app in openApps where apps[app.id] == nil {
            apps[app.id] = App(name: app.name, pid: app.pid)
        }
        for (id, app) in apps {
            apps[id]?.processes.sort()
            if app.processes.isEmpty, kill(app.pid, 0) != 0, errno == ESRCH { forget(id) }
        }
        publish()
        for id in apps.keys { reconcile(id) }
    }

    private func forget(_ id: String) {
        apps[id] = nil
        gains[id] = nil
        remove(id)
        cancelSilenceCheck(id)
    }

    private func publish() {
        let list = apps.map { SoundApp(id: $0.key, name: $0.value.name) }.sorted { $0.id < $1.id }
        guard list != published else { return }
        published = list
        onApps(list)
    }

    /// The app a process belongs to: a helper of Chrome is Chrome. Palma is skipped.
    private static func owner(of pid: pid_t) -> (id: String, name: String, pid: pid_t, isInDock: Bool)? {
        // The services of the system, such as the one that plays for Safari, are outside
        // the bundle of their app. macOS knows who is responsible for them.
        var app = bundle(of: pid)
        if app == nil, let responsible = responsiblePID(pid), responsible != pid {
            app = bundle(of: responsible)
        }
        guard let app, let id = app.bundleIdentifier, id != Bundle.main.bundleIdentifier else { return nil }
        guard let running = NSRunningApplication.runningApplications(withBundleIdentifier: id).first,
              running.activationPolicy != .prohibited, running.processIdentifier != getpid() else { return nil }
        let name = running.localizedName ?? app.bundleURL.deletingPathExtension().lastPathComponent
        return (id, name, running.processIdentifier, running.activationPolicy == .regular)
    }

    /// The outermost ".app" around the program of a process.
    private static func bundle(of pid: pid_t) -> Bundle? {
        var buffer = [CChar](repeating: 0, count: 4 * Int(MAXPATHLEN))
        guard proc_pidpath(pid, &buffer, UInt32(buffer.count)) > 0 else { return nil }
        let parts = (String(cString: buffer) as NSString).pathComponents
        guard let end = parts.firstIndex(where: { $0.hasSuffix(".app") }) else { return nil }
        return Bundle(path: NSString.path(withComponents: Array(parts[...end])))
    }

    private static func responsiblePID(_ pid: pid_t) -> pid_t? {
        typealias Function = @convention(c) (pid_t) -> pid_t
        // Not public: without it, only the helpers inside the bundle are joined.
        guard let symbol = dlsym(UnsafeMutableRawPointer(bitPattern: -2),
                                 "responsibility_get_pid_responsible_for_pid") else { return nil }
        let responsible = unsafeBitCast(symbol, to: Function.self)(pid)
        return responsible > 0 ? responsible : nil
    }

    // MARK: - Taps

    /// Makes the tap of an app be what its volume and its state ask for.
    private func reconcile(_ id: String) {
        guard isRunning, let app = apps[id] else { return }
        let gain = gains[id] ?? 1
        guard gain < 1 else {
            cancelSilenceCheck(id)
            release(id)
            return
        }
        removals.removeValue(forKey: id)?.cancel()
        guard !app.processes.isEmpty, output != 0 else {
            remove(id)
            cancelSilenceCheck(id)
            return
        }

        let silences = heard.contains(id)
        if let chain = chains[id], chain.processes != app.processes || chain.silences != silences {
            remove(id)
        }
        do {
            let chain = try chains[id] ?? makeChain(id, processes: app.processes, silences: silences)
            chains[id] = chain
            chain.setGain(gain)
            // Stopped while the app is not playing, so the Mac can rest and sleep.
            try chain.setRunning(app.isPlaying)
        } catch {
            // Without a tap the app keeps its normal sound.
            remove(id)
        }
        if app.isPlaying, !silences, chains[id] != nil {
            checkSilence(id)
        } else {
            cancelSilenceCheck(id)
        }
    }

    private func makeChain(_ id: String, processes: [AudioObjectID], silences: Bool) throws -> TapChain {
        let description = CATapDescription(stereoMixdownOfProcesses: processes)
        let chain = try TapChain(description: description, output: output, silences: silences,
                                 gain: silences ? (gains[id] ?? 1) : 0)
        chain.processes = processes
        if !silences {
            chain.onHeard(queue) { [weak self] in
                guard let self, self.isRunning else { return }
                self.heard.insert(id)
                self.reconcile(id)
            }
        }
        return chain
    }

    /// Back to the normal volume: the copy goes up first, so the change does not click.
    private func release(_ id: String) {
        guard let chain = chains[id], removals[id] == nil else { return }
        guard chain.silences else {
            remove(id)
            return
        }
        chain.setGain(1)
        let removal = DispatchWorkItem { [weak self] in self?.remove(id) }
        removals[id] = removal
        queue.asyncAfter(deadline: .now() + 0.15, execute: removal)
    }

    private func remove(_ id: String) {
        removals.removeValue(forKey: id)?.cancel()
        chains.removeValue(forKey: id)?.destroy()
    }

    /// One wait of 3 seconds: an app that plays and only gives silence means no permission.
    /// Once any sound has arrived the permission is there, and silence is only a pause.
    private func checkSilence(_ id: String) {
        guard heard.isEmpty, silenceChecks[id] == nil else { return }
        let check = DispatchWorkItem { [weak self] in
            guard let self, self.isRunning else { return }
            self.silenceChecks[id] = nil
            guard self.heard.isEmpty, !self.chains.values.contains(where: \.hasHeard) else { return }
            self.stop()
            self.onBlocked()
        }
        silenceChecks[id] = check
        queue.asyncAfter(deadline: .now() + 3, execute: check)
    }

    private func cancelSilenceCheck(_ id: String) {
        silenceChecks.removeValue(forKey: id)?.cancel()
    }

    // MARK: - Output

    /// Another output, or another sample rate, makes the taps again.
    private func watchOutput() {
        if output != 0 { unlisten(output, kAudioDevicePropertyNominalSampleRate) }
        output = Self.defaultOutput()
        if output != 0 { listen(output, kAudioDevicePropertyNominalSampleRate) }
    }

    fileprivate func changed(_ selectors: [AudioObjectPropertySelector]) {
        guard isRunning else { return }
        if selectors.contains(kAudioHardwarePropertyServiceRestarted) {
            // The audio server forgot everything, the listeners too.
            watchedProcesses = []
            for selector in Self.systemSelectors {
                unlisten(Self.system, selector)
                listen(Self.system, selector)
            }
        }
        let outputChanged = selectors.contains {
            $0 == kAudioHardwarePropertyDefaultOutputDevice || $0 == kAudioDevicePropertyNominalSampleRate
                || $0 == kAudioHardwarePropertyServiceRestarted
        }
        if outputChanged {
            for id in Array(chains.keys) { remove(id) }
            watchOutput()
        }
        scan()
    }

    // MARK: - Properties

    private func listen(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector) {
        var address = Self.address(selector)
        AudioObjectAddPropertyListener(object, &address, propertyChanged, listener)
    }

    private func unlisten(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector) {
        var address = Self.address(selector)
        AudioObjectRemovePropertyListener(object, &address, propertyChanged, listener)
    }

    static func address(_ selector: AudioObjectPropertySelector,
                        _ scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal)
        -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain)
    }

    /// `initial` gives the type and the size of the property. Only for plain values.
    static func value<T>(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector, _ initial: T,
                         scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) -> T? {
        var address = address(selector, scope)
        var value = initial
        var size = UInt32(MemoryLayout<T>.size)
        let status = withUnsafeMutableBytes(of: &value) {
            AudioObjectGetPropertyData(object, &address, 0, nil, &size, $0.baseAddress!)
        }
        return status == noErr ? value : nil
    }

    static func array(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector,
                      scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) -> [AudioObjectID] {
        var address = address(selector, scope)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(object, &address, 0, nil, &size) == noErr, size > 0 else { return [] }
        var list = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size)
        guard AudioObjectGetPropertyData(object, &address, 0, nil, &size, &list) == noErr else { return [] }
        return Array(list.prefix(Int(size) / MemoryLayout<AudioObjectID>.size))
    }

    private static func defaultOutput() -> AudioObjectID {
        value(system, kAudioHardwarePropertyDefaultOutputDevice, AudioObjectID(0)) ?? 0
    }

    private static func processObject(of pid: pid_t) -> AudioObjectID? {
        var address = address(kAudioHardwarePropertyTranslatePIDToProcessObject)
        var pid = pid
        var object = AudioObjectID(0)
        var size = UInt32(MemoryLayout<AudioObjectID>.size)
        let status = AudioObjectGetPropertyData(system, &address, UInt32(MemoryLayout<pid_t>.size), &pid,
                                                &size, &object)
        return status == noErr && object != 0 ? object : nil
    }
}

private final class Listener {
    weak var engine: TapEngine?
    init(_ engine: TapEngine) { self.engine = engine }
}

/// Called by Core Audio on its own thread.
private func propertyChanged(_: AudioObjectID, count: UInt32,
                             addresses: UnsafePointer<AudioObjectPropertyAddress>,
                             client: UnsafeMutableRawPointer?) -> OSStatus {
    guard let client,
          let engine = Unmanaged<Listener>.fromOpaque(client).takeUnretainedValue().engine else { return noErr }
    let selectors = (0..<Int(count)).map { addresses[$0].mSelector }
    engine.queue.async { engine.changed(selectors) }
    return noErr
}
