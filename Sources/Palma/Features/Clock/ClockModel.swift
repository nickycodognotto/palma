import AppKit
import Clock
import Notices

/// The timer and the alarm. Everything is saved, and nothing ticks: after `start()`
/// there is a single wait for whatever is due next.
@MainActor
final class ClockModel: ObservableObject {
    @Published private(set) var countdown: Countdown?
    @Published private(set) var alarm: Alarm
    @Published private(set) var isAlarmOn: Bool

    private enum Key {
        static let countdown = "clock.countdown"
        static let alarm = "clock.alarm"
        static let isAlarmOn = "clock.alarmOn"
        static let armedAt = "clock.alarmArmedAt"
        static let rangAt = "clock.alarmRangAt"
    }

    /// An alarm later than this waits for the next day.
    private static let tolerance: TimeInterval = 600

    private let context: FeatureContext
    /// The alarm only rings for times after this one.
    private var armedAt: Date
    private var rangAt: Date?
    private var isStarted = false
    private var pending: DispatchWorkItem?
    private var observers: [NSObjectProtocol] = []

    init(context: FeatureContext) {
        self.context = context
        let store = context.store
        countdown = Self.load(Countdown.self, Key.countdown, from: store)
        alarm = Self.load(Alarm.self, Key.alarm, from: store) ?? Alarm(hour: 18, minute: 30)
        isAlarmOn = store.bool(forKey: Key.isAlarmOn)
        armedAt = store.object(forKey: Key.armedAt) as? Date ?? context.now()
        rangAt = store.object(forKey: Key.rangAt) as? Date
    }

    /// Seconds left on the timer, or zero without one.
    var remaining: Double {
        countdown?.remaining(at: context.now()) ?? 0
    }

    func start() {
        guard !isStarted else { return }
        isStarted = true
        observe(NSWorkspace.didWakeNotification, in: NSWorkspace.shared.notificationCenter)
        observe(.NSSystemClockDidChange, in: .default)
        observe(.NSSystemTimeZoneDidChange, in: .default)
        check()
    }

    func startTimer(seconds: Double) {
        guard seconds > 0 else { return }
        setCountdown(Countdown(seconds: seconds, startedAt: context.now()))
    }

    func stopTimer() {
        setCountdown(nil)
    }

    func pauseTimer() {
        // A timer that is already over rings instead of pausing at zero.
        check()
        guard var paused = countdown else { return }
        paused.pause(at: context.now())
        setCountdown(paused)
    }

    func resumeTimer() {
        guard var resumed = countdown else { return }
        resumed.resume(at: context.now())
        setCountdown(resumed)
    }

    func setAlarm(hour: Int, minute: Int) {
        alarm = Alarm(hour: hour, minute: minute)
        save(alarm, Key.alarm)
        arm()
    }

    func setAlarmOn(_ isOn: Bool) {
        guard isOn != isAlarmOn else { return }
        isAlarmOn = isOn
        context.store.set(isOn, forKey: Key.isAlarmOn)
        arm()
    }

    /// Fires what is already due.
    func check() {
        checkTimer()
        checkAlarm()
        schedule()
    }

    // MARK: Due

    private func checkTimer() {
        let now = context.now()
        guard let countdown, !countdown.isPaused, countdown.isDone(at: now) else { return }
        self.countdown = nil
        context.store.removeObject(forKey: Key.countdown)
        let notice = Notice(id: "timer.done", source: "timer", title: "Tempo esgotado",
                            detail: "Hora de uma pausa", actions: ["+5 min", "Parar"])
        // "Parar" only dismisses: this timer is over, and a newer one must go on.
        context.notices.post(notice) { [weak self] index in
            self?.context.silenceClock()
            if index == 0 { self?.startTimer(seconds: 300) }
        }
        ring()
    }

    private func checkAlarm() {
        guard isAlarmOn else { return }
        let now = context.now()
        // The clock was set back: do not stay silent until it catches up.
        if armedAt > now { saveArmedAt(now) }
        let calendar = Calendar.current
        let due = alarm.next(after: now.addingTimeInterval(-Self.tolerance - 1), calendar: calendar)
        guard due <= now, now.timeIntervalSince(due) <= Self.tolerance, due > armedAt else { return }
        if let rangAt, calendar.isDate(rangAt, inSameDayAs: due) { return }
        rangAt = due
        context.store.set(due, forKey: Key.rangAt)
        let notice = Notice(id: "timer.alarm", source: "timer", title: "Alarme",
                            detail: String(format: "%02d:%02d", alarm.hour, alarm.minute),
                            actions: ["Ok"])
        context.notices.post(notice) { [weak self] _ in self?.context.silenceClock() }
        ring()
    }

    /// With its notice silenced, there is no sound either.
    private func ring() {
        guard context.preferences.isOn(.clockSound), context.preferences.isOn(.noticeTimer) else { return }
        context.ringClock()
    }

    /// A new time, or the switch: it counts from the next occurrence on.
    private func arm() {
        saveArmedAt(context.now())
        rangAt = nil
        context.store.removeObject(forKey: Key.rangAt)
        schedule()
    }

    // MARK: Waiting

    private func schedule() {
        pending?.cancel()
        pending = nil
        guard isStarted else { return }
        let now = context.now()
        var waits: [TimeInterval] = []
        if let countdown, !countdown.isPaused {
            waits.append(countdown.remaining(at: now))
        }
        if isAlarmOn {
            waits.append(alarm.next(after: now, calendar: .current).timeIntervalSince(now))
        }
        guard let wait = waits.min() else { return }
        let work = DispatchWorkItem { [weak self] in
            MainActor.assumeIsolated { self?.check() }
        }
        pending = work
        // Wall clock, and a little late, so the time has certainly passed.
        DispatchQueue.main.asyncAfter(wallDeadline: .now() + wait + 0.05, execute: work)
    }

    private func observe(_ name: Notification.Name, in center: NotificationCenter) {
        observers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.check() }
        })
    }

    // MARK: Saving

    private func setCountdown(_ new: Countdown?) {
        countdown = new
        if let new {
            save(new, Key.countdown)
        } else {
            context.store.removeObject(forKey: Key.countdown)
        }
        schedule()
    }

    private func saveArmedAt(_ date: Date) {
        armedAt = date
        context.store.set(date, forKey: Key.armedAt)
    }

    private func save(_ value: some Encodable, _ key: String) {
        context.store.set(try? JSONEncoder().encode(value), forKey: key)
    }

    private static func load<Value: Decodable>(_: Value.Type, _ key: String, from store: UserDefaults) -> Value? {
        store.data(forKey: key).flatMap { try? JSONDecoder().decode(Value.self, from: $0) }
    }
}
