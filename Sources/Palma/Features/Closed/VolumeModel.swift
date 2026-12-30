import AudioToolbox
import CoreAudio
import Foundation

/// The volume of the default output of the Mac. CoreAudio tells when it changes:
/// there is no timer, and reading it needs no permission.
@MainActor
final class VolumeModel: ObservableObject {
    /// From 0 to 1.
    @Published private(set) var level: Double = 0
    @Published private(set) var isMuted = false

    private let context: FeatureContext
    /// Shows the volume in the notch.
    var onChange: () -> Void = {}

    /// False until the first reading of the current output, which is only kept.
    private var hasRead = false
    private var device = AudioObjectID(kAudioObjectUnknown)
    private var isStarted = false

    init(context: FeatureContext) {
        self.context = context
    }

    /// The model lives as long as the app, so the listeners never outlive it.
    func start() {
        guard !isStarted else { return }
        isStarted = true
        var address = Self.defaultOutput
        AudioObjectAddPropertyListener(AudioObjectID(kAudioObjectSystemObject), &address,
                                       volumeListener, Unmanaged.passUnretained(self).toOpaque())
        outputChanged()
    }

    func read(level: Double, isMuted: Bool) {
        let changed = level != self.level || isMuted != self.isMuted
        let isFirst = !hasRead
        hasRead = true
        if level != self.level { self.level = level }
        if isMuted != self.isMuted { self.isMuted = isMuted }
        if changed, !isFirst, context.preferences.isOn(.volumeInNotch) { onChange() }
    }

    /// Something CoreAudio was asked to watch changed.
    fileprivate func changed() {
        if Self.currentOutput() != device {
            outputChanged()
        } else {
            readDevice()
        }
    }

    /// Listens to the new output and keeps its value without showing it.
    private func outputChanged() {
        let new = Self.currentOutput()
        guard new != device else { return }
        let client = Unmanaged.passUnretained(self).toOpaque()
        for var address in Self.watched where device != kAudioObjectUnknown {
            AudioObjectRemovePropertyListener(device, &address, volumeListener, client)
        }
        device = new
        hasRead = false
        guard new != kAudioObjectUnknown else { return }
        for var address in Self.watched where AudioObjectHasProperty(new, &address) {
            AudioObjectAddPropertyListener(new, &address, volumeListener, client)
        }
        readDevice()
    }

    /// An output without volume control stays quiet.
    private func readDevice() {
        var volume = Float32(0)
        guard Self.get(device, Self.volume, into: &volume) else { return }
        var mute = UInt32(0)
        let isMuted = Self.get(device, Self.mute, into: &mute) && mute != 0
        read(level: min(max(Double(volume), 0), 1), isMuted: isMuted)
    }

    // MARK: CoreAudio

    private static var defaultOutput: AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultOutputDevice,
                                   mScope: kAudioObjectPropertyScopeGlobal,
                                   mElement: kAudioObjectPropertyElementMain)
    }

    /// The volume the menu bar shows, even on outputs that only have one per channel.
    private static var volume: AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
                                   mScope: kAudioDevicePropertyScopeOutput,
                                   mElement: kAudioObjectPropertyElementMain)
    }

    private static var mute: AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyMute,
                                   mScope: kAudioDevicePropertyScopeOutput,
                                   mElement: kAudioObjectPropertyElementMain)
    }

    private static var watched: [AudioObjectPropertyAddress] { [volume, mute] }

    private static func currentOutput() -> AudioObjectID {
        var device = AudioObjectID(kAudioObjectUnknown)
        _ = get(AudioObjectID(kAudioObjectSystemObject), defaultOutput, into: &device)
        return device
    }

    private static func get<Value>(_ object: AudioObjectID, _ address: AudioObjectPropertyAddress,
                                   into value: inout Value) -> Bool {
        var address = address
        var size = UInt32(MemoryLayout<Value>.size)
        return withUnsafeMutablePointer(to: &value) {
            AudioObjectGetPropertyData(object, &address, 0, nil, &size, $0) == noErr
        }
    }
}

/// CoreAudio calls it on a thread of its own. A plain function, so it can be removed later.
private func volumeListener(_: AudioObjectID, _: UInt32,
                            _: UnsafePointer<AudioObjectPropertyAddress>,
                            _ client: UnsafeMutableRawPointer?) -> OSStatus {
    guard let client else { return noErr }
    let model = Unmanaged<VolumeModel>.fromOpaque(client).takeUnretainedValue()
    DispatchQueue.main.async {
        MainActor.assumeIsolated { model.changed() }
    }
    return noErr
}
