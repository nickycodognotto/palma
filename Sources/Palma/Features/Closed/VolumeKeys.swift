import AppKit
import ApplicationServices

/// A volume key of the keyboard, as macOS reports it.
struct VolumeKey: Equatable {
    enum Kind: Equatable { case up, down, mute }
    let kind: Kind
    let isDown: Bool
    /// Held down.
    let isRepeat: Bool

    /// `data` is the `data1` of a system event of subtype 8. Nil for the other special keys.
    init?(data: Int) {
        switch (data >> 16) & 0xffff {
        case 0: kind = .up
        case 1: kind = .down
        case 7: kind = .mute
        default: return nil
        }
        isDown = (data >> 8) & 0xff == 0x0a
        isRepeat = data & 1 == 1
    }

    /// The 16 steps of macOS, or quarters of them.
    static func level(from level: Double, up: Bool, fine: Bool) -> Double {
        let steps: Double = fine ? 64 : 16
        let position = level * steps
        // From between two steps, the next one in that direction.
        let next = up ? (position + 0.01).rounded(.down) + 1 : (position - 0.01).rounded(.up) - 1
        return min(max(next / steps, 0), 1)
    }
}

/// Receives the volume keys before macOS, so its own notice does not appear.
/// macOS only allows it with the Accessibility permission.
@MainActor
final class VolumeKeyTap {
    /// Returns false to leave the key to macOS.
    private let handle: (VolumeKey, _ fine: Bool) -> Bool
    private var port: CFMachPort?
    private var source: CFRunLoopSource?

    init(handle: @escaping (VolumeKey, _ fine: Bool) -> Bool) {
        self.handle = handle
    }

    var isRunning: Bool { port != nil }

    func start() -> Bool {
        guard port == nil else { return true }
        let systemDefined = CGEventMask(1) << CGEventMask(NSEvent.EventType.systemDefined.rawValue)
        guard let port = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
                                           eventsOfInterest: systemDefined, callback: volumeKeyPressed,
                                           userInfo: Unmanaged.passUnretained(self).toOpaque()) else { return false }
        self.port = port
        source = CFMachPortCreateRunLoopSource(nil, port, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        return true
    }

    func stop() {
        guard let port else { return }
        CGEvent.tapEnable(tap: port, enable: false)
        CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
        CFMachPortInvalidate(port)
        self.port = nil
        source = nil
    }

    /// True when the key was used here.
    fileprivate func received(_ type: CGEventType, _ event: CGEvent) -> Bool {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let port { CGEvent.tapEnable(tap: port, enable: true) }
            return false
        }
        guard type.rawValue == NSEvent.EventType.systemDefined.rawValue, let event = NSEvent(cgEvent: event),
              event.subtype.rawValue == 8, let key = VolumeKey(data: event.data1) else { return false }
        let flags = event.modifierFlags
        // Option alone opens the settings of macOS.
        if flags.contains(.option), !flags.contains(.shift) { return false }
        return handle(key, flags.contains(.option))
    }
}

/// Runs on the main run loop, where the tap was added.
private func volumeKeyPressed(_: CGEventTapProxy, type: CGEventType, event: CGEvent,
                              client: UnsafeMutableRawPointer?) -> Unmanaged<CGEvent>? {
    guard let client else { return Unmanaged.passUnretained(event) }
    let isUsed = MainActor.assumeIsolated {
        Unmanaged<VolumeKeyTap>.fromOpaque(client).takeUnretainedValue().received(type, event)
    }
    return isUsed ? nil : Unmanaged.passUnretained(event)
}
