import AppKit
import ApplicationServices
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

    /// The person wants only the notice of the notch.
    @Published private(set) var hidesApple: Bool
    /// It is on, but macOS has not allowed it.
    @Published private(set) var needsPermission = false

    private static let hidesAppleKey = "volume.hidesApple"
    private let context: FeatureContext
    private lazy var keys = VolumeKeyTap { [weak self] in self?.pressed($0, fine: $1) ?? false }
    private lazy var click = NSSound(contentsOfFile: "/System/Library/LoginPlugins/BezelServices.loginPlugin/Contents/Resources/volume.aiff",
                                     byReference: true)
    /// Shows the volume in the notch.
    var onChange: () -> Void = {}

    /// False until the first reading of the current output, which is only kept.
    private var hasRead = false
    private var device = AudioObjectID(kAudioObjectUnknown)
    private var isStarted = false

    init(context: FeatureContext) {
        self.context = context
        hidesApple = context.store.bool(forKey: Self.hidesAppleKey)
    }

    /// The model lives as long as the app, so the listeners never outlive it.
    func start() {
        guard !isStarted else { return }
        isStarted = true
        var address = Self.defaultOutput
        AudioObjectAddPropertyListener(AudioObjectID(kAudioObjectSystemObject), &address,
                                       volumeListener, Unmanaged.passUnretained(self).toOpaque())
        outputChanged()
        // macOS tells every app when the list of Accessibility changes, a little before it is ready.
        DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("com.apple.accessibility.api"), object: nil, queue: .main
        ) { [weak self] _ in
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                MainActor.assumeIsolated { self?.updateKeys() }
            }
        }
        updateKeys()
    }

    func setHidesApple(_ on: Bool) {
        hidesApple = on
        context.store.set(on, forKey: Self.hidesAppleKey)
        if on, !AXIsProcessTrusted() {
            _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
        }
        updateKeys()
    }

    /// Without the notice of the notch, the one of macOS stays.
    func updateKeys() {
        guard isStarted, hidesApple, context.preferences.isOn(.volumeInNotch) else {
            needsPermission = false
            keys.stop()
            return
        }
        // Never keeps a tap that lost its permission: the keys could stop.
        guard AXIsProcessTrusted() else {
            keys.stop()
            needsPermission = true
            return
        }
        needsPermission = !keys.start()
    }

    /// Does what macOS would. False when this output has no volume to change.
    private func pressed(_ key: VolumeKey, fine: Bool) -> Bool {
        guard Self.canSet(device, key.kind == .mute ? Self.mute : Self.volume) else { return false }
        guard key.isDown else {
            if key.kind != .mute { playClick() }
            return true
        }
        if key.kind == .mute {
            if !key.isRepeat { Self.set(device, Self.mute, to: UInt32(isMuted ? 0 : 1)) }
        } else {
            if isMuted { Self.set(device, Self.mute, to: UInt32(0)) }
            Self.set(device, Self.volume, to: Float32(VolumeKey.level(from: level, up: key.kind == .up, fine: fine)))
        }
        readDevice()
        // Also at the ends, where nothing changes.
        onChange()
        return true
    }

    /// Only for who turned it on in the settings of macOS.
    private func playClick() {
        guard UserDefaults.standard.integer(forKey: "com.apple.sound.beep.feedback") == 1 else { return }
        click?.stop()
        click?.play()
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

    private static func canSet(_ object: AudioObjectID, _ address: AudioObjectPropertyAddress) -> Bool {
        var address = address
        var can = DarwinBoolean(false)
        return AudioObjectIsPropertySettable(object, &address, &can) == noErr && can.boolValue
    }

    private static func set<Value: BitwiseCopyable>(_ object: AudioObjectID, _ address: AudioObjectPropertyAddress, to value: Value) {
        var address = address
        var value = value
        AudioObjectSetPropertyData(object, &address, 0, nil, UInt32(MemoryLayout<Value>.size), &value)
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
