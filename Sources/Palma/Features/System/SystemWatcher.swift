import AppKit
import CoreAudio
import CoreWLAN
import Network
import SystemStats

/// Listens to the Mac for the notices of `SystemModel`. Everything here waits for
/// the system to call; the disk is the only thing looked at from time to time.
@MainActor
final class SystemWatcher {
    private weak var model: SystemModel?

    private let wifi = NWPathMonitor(requiredInterfaceType: .wifi)
    /// The wait before a lost connection counts as a drop.
    private var wifiDrop: DispatchWorkItem?
    private var isWifiOut = false
    private var isAsleep = false

    /// The headphones that are the sound output now.
    private var headphones: String?
    /// The notice that waits for the charge.
    private var headphonesNotice: Task<Void, Never>?
    /// Devices whose data source is already being listened to.
    private var listenedDevices: Set<AudioObjectID> = []

    private let disk = NSBackgroundActivityScheduler(identifier: "app.palma.Palma.disk")

    init(model: SystemModel) {
        self.model = model
        watchWifi()
        watchHeadphones()
        watchDisk()
    }

    // MARK: Wi-Fi

    private func watchWifi() {
        wifi.pathUpdateHandler = { [weak self] path in
            let isConnected = path.status == .satisfied
            MainActor.assumeIsolated { self?.wifiPathChanged(isConnected: isConnected) }
        }
        wifi.start(queue: .main)
        // The clock of the wait stops while the Mac sleeps, so a wait never crosses a sleep.
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.willSleep() }
        }
        center.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.didWake() }
        }
    }

    private func willSleep() {
        isAsleep = true
        wifiDrop?.cancel()
        wifiDrop = nil
    }

    /// The Mac has the whole wait again to reconnect.
    private func didWake() {
        isAsleep = false
        if isWifiOut { waitForWifi() }
    }

    private func wifiPathChanged(isConnected: Bool) {
        isWifiOut = !isConnected
        if isConnected {
            wifiDrop?.cancel()
            wifiDrop = nil
            model?.wifiChanged(isConnected: true)
        } else {
            waitForWifi()
        }
    }

    private func waitForWifi() {
        guard !isAsleep, wifiDrop == nil else { return }
        let work = DispatchWorkItem { [weak self] in
            MainActor.assumeIsolated { self?.wifiStayedOut() }
        }
        wifiDrop = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 5, execute: work)
    }

    private func wifiStayedOut() {
        wifiDrop = nil
        if CWWiFiClient.shared().interface()?.powerOn() == true {
            model?.wifiChanged(isConnected: false)
        } else {
            model?.wifiTurnedOff()
        }
    }

    // MARK: Headphones

    private func watchHeadphones() {
        var address = Self.address(kAudioHardwarePropertyDefaultOutputDevice)
        AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &address, .main) { [weak self] _, _ in
            MainActor.assumeIsolated { self?.outputChanged() }
        }
        // What is already connected is only remembered.
        headphones = currentHeadphones()?.uid
    }

    private func outputChanged() {
        let current = currentHeadphones()
        defer { headphones = current?.uid }
        guard current?.uid != headphones else { return }
        // They left or others came in: the notice still waiting is old.
        headphonesNotice?.cancel()
        guard let current else { return }
        headphonesNotice = Task { [weak model] in
            await model?.headphonesConnected(name: current.name, isBluetooth: current.isBluetooth)
        }
    }

    /// Nil when the sound does not go to headphones.
    private func currentHeadphones() -> (uid: String, name: String, isBluetooth: Bool)? {
        let system = AudioObjectID(kAudioObjectSystemObject)
        guard let device: AudioObjectID = Self.value(system, kAudioHardwarePropertyDefaultOutputDevice),
              device != kAudioObjectUnknown else { return nil }
        listenToDataSource(of: device)
        guard Self.isHeadphones(device),
              let uid = Self.string(device, kAudioDevicePropertyDeviceUID),
              let name = Self.string(device, kAudioObjectPropertyName) else { return nil }
        return (uid, name, Self.isBluetooth(device))
    }

    /// Some Macs keep the same device when something is plugged into the jack.
    private func listenToDataSource(of device: AudioObjectID) {
        var address = Self.address(kAudioDevicePropertyDataSource, scope: kAudioObjectPropertyScopeOutput)
        guard !listenedDevices.contains(device), AudioObjectHasProperty(device, &address) else { return }
        listenedDevices.insert(device)
        AudioObjectAddPropertyListenerBlock(device, &address, .main) { [weak self] _, _ in
            MainActor.assumeIsolated { self?.outputChanged() }
        }
    }

    private static func isBluetooth(_ device: AudioObjectID) -> Bool {
        let transport: UInt32? = value(device, kAudioDevicePropertyTransportType)
        return transport == kAudioDeviceTransportTypeBluetooth || transport == kAudioDeviceTransportTypeBluetoothLE
    }

    private static func isHeadphones(_ device: AudioObjectID) -> Bool {
        if isBluetooth(device) { return true }
        // The jack of the Mac. 'hdpn' is the headphone data source.
        let source: UInt32? = value(device, kAudioDevicePropertyDataSource, scope: kAudioObjectPropertyScopeOutput)
        if source == 0x6864_706e { return true }
        // Headphones on USB say so in their stream.
        let stream: AudioStreamID? = value(device, kAudioDevicePropertyStreams, scope: kAudioObjectPropertyScopeOutput)
        guard let stream else { return false }
        let terminal: UInt32? = value(stream, kAudioStreamPropertyTerminalType)
        return terminal == kAudioStreamTerminalTypeHeadphones
    }

    private static func address(_ selector: AudioObjectPropertySelector,
                                scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal)
        -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain)
    }

    /// A 32-bit property. Of a list, the first item.
    private static func value(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector,
                              scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) -> UInt32? {
        var address = address(selector, scope: scope)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(object, &address, 0, nil, &size) == noErr,
              size >= UInt32(MemoryLayout<UInt32>.size) else { return nil }
        var values = [UInt32](repeating: 0, count: Int(size) / MemoryLayout<UInt32>.size)
        guard AudioObjectGetPropertyData(object, &address, 0, nil, &size, &values) == noErr else { return nil }
        return values.first
    }

    private static func string(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector) -> String? {
        var address = address(selector)
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        var result: Unmanaged<CFString>?
        guard AudioObjectGetPropertyData(object, &address, 0, nil, &size, &result) == noErr else { return nil }
        return result?.takeRetainedValue() as String?
    }

    // MARK: Disk

    private func watchDisk() {
        disk.repeats = true
        disk.interval = 30 * 60
        disk.tolerance = 10 * 60
        disk.qualityOfService = .utility
        disk.schedule { [weak self] completion in
            DispatchQueue.main.async {
                MainActor.assumeIsolated { self?.checkDisk() }
                completion(.finished)
            }
        }
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification,
                                                          object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.checkDisk() }
        }
        checkDisk()
    }

    private func checkDisk() {
        let sample = Stats.sample()
        // A disk that could not be read is not a full one.
        guard sample.diskTotal > 0 else { return }
        model?.diskChecked(free: sample.diskFree)
    }
}
