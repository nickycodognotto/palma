import Carbon.HIToolbox

/// Catches Escape while the notch is open, without taking the keyboard from the
/// app in use and without asking for the Accessibility permission.
@MainActor
final class EscapeKey {
    private let action: () -> Void
    private var hotKey: EventHotKeyRef?
    private var handler: EventHandlerRef?

    init(action: @escaping () -> Void) {
        self.action = action
        var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        // This object lives as long as the app, so the unretained pointer stays valid.
        InstallEventHandler(GetApplicationEventTarget(), { _, _, context in
            guard let context else { return noErr }
            MainActor.assumeIsolated {
                Unmanaged<EscapeKey>.fromOpaque(context).takeUnretainedValue().action()
            }
            return noErr
        }, 1, &type, Unmanaged.passUnretained(self).toOpaque(), &handler)
    }

    var isEnabled = false {
        didSet {
            guard isEnabled != oldValue else { return }
            if isEnabled {
                let id = EventHotKeyID(signature: OSType(0x504C_4D41), id: 1) // "PLMA"
                RegisterEventHotKey(UInt32(kVK_Escape), 0, id, GetApplicationEventTarget(), 0, &hotKey)
            } else if let hotKey {
                UnregisterEventHotKey(hotKey)
                self.hotKey = nil
            }
        }
    }
}
