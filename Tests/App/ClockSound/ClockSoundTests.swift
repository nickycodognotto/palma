import Foundation
import Testing
import Preferences
@testable import Palma

@MainActor private final class Bell {
    let context: FeatureContext
    let model: ClockModel
    var rings = 0, silences = 0

    init() {
        let name = "palma-test-\(UUID().uuidString)"
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        context = FeatureContext(folder: folder, store: UserDefaults(suiteName: name)!, uptime: { 0 }, home: folder)
        context.now = { time(9, 0) }
        model = ClockModel(context: context)
        context.ringClock = { [weak self] in self?.rings += 1 }
        context.silenceClock = { [weak self] in self?.silences += 1 }
    }

    func endTimer() {
        model.startTimer(seconds: 60)
        let end = context.now().addingTimeInterval(60)
        context.now = { end }
        model.check()
    }
}

private func time(_ hour: Int, _ minute: Int) -> Date {
    Calendar.current.date(from: DateComponents(year: 2026, month: 3, day: 10, hour: hour, minute: minute))!
}

@MainActor @Test func theTimerRingsOnce() {
    let bell = Bell()
    bell.model.startTimer(seconds: 60)
    bell.model.check()
    #expect(bell.rings == 0)
    bell.endTimer()
    #expect(bell.rings == 1)
    bell.model.check()
    #expect(bell.rings == 1)
    bell.context.notices.act(1)
    #expect(bell.silences == 1)
}

@MainActor @Test func theAlarmRingsAndStops() {
    let bell = Bell()
    bell.model.setAlarm(hour: 10, minute: 15)
    bell.model.setAlarmOn(true)
    bell.context.now = { time(10, 15) }
    bell.model.check()
    #expect(bell.rings == 1)
    #expect(bell.context.notices.current?.title == "Alarme")
    bell.context.notices.act(0)
    #expect(bell.silences == 1)
}

@MainActor @Test func theSoundCanBeTurnedOff() {
    let bell = Bell()
    bell.context.preferences.set(.clockSound, on: false)
    bell.endTimer()
    #expect(bell.rings == 0)
    #expect(bell.context.notices.current?.title == "Tempo esgotado")
}

@MainActor @Test func noNoticeMeansNoSound() {
    let bell = Bell()
    bell.context.preferences.set(.noticeTimer, on: false)
    bell.context.notices.preferencesChanged()
    bell.endTimer()
    #expect(bell.rings == 0)
}

@MainActor @Test func theSoundExistsInTheSystem() {
    #expect(ClockSound.makeSound() != nil)
}
