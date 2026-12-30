import AppKit

/// The sound of the timer and the alarm.
@MainActor
enum ClockSound {
    private static let repetitions = 3
    private static let player = Player()

    /// A new instance each time, so nothing else in the app shares its delegate.
    static func makeSound() -> NSSound? {
        NSSound(named: "Glass")?.copy() as? NSSound
    }

    /// Plays three times in a row and stops by itself.
    static func ring() {
        silence()
        player.play(times: repetitions)
    }

    static func silence() {
        player.stop()
    }

    /// Holds the sound while it plays. Each end starts the next one, without a timer.
    @MainActor
    private final class Player: NSObject, NSSoundDelegate {
        private var sound: NSSound?
        private var remaining = 0

        func play(times: Int) {
            guard let next = ClockSound.makeSound() else {
                NSSound.beep()
                return
            }
            remaining = times - 1
            sound = next
            next.delegate = self
            if !next.play() { stop() }
        }

        func stop() {
            // Without the delegate first: stopping must not count as an end.
            sound?.delegate = nil
            sound?.stop()
            sound = nil
            remaining = 0
        }

        nonisolated func sound(_ sound: NSSound, didFinishPlaying finished: Bool) {
            let ended = ObjectIdentifier(sound)
            MainActor.assumeIsolated {
                guard let current = self.sound, ObjectIdentifier(current) == ended else { return }
                if finished && remaining > 0 {
                    play(times: remaining)
                } else {
                    stop()
                }
            }
        }
    }
}
