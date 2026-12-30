import Foundation
import Testing
import Clock
@testable import Palma

@MainActor private func makeContext() -> FeatureContext {
    let name = "palma-test-\(UUID().uuidString)"
    return FeatureContext(folder: FileManager.default.temporaryDirectory.appendingPathComponent(name),
                          store: UserDefaults(suiteName: name)!, uptime: { 0 })
}

private func today(_ hour: Int, _ minute: Int, day: Int = 10) -> Date {
    Calendar.current.date(from: DateComponents(year: 2026, month: 3, day: day, hour: hour, minute: minute))!
}

@MainActor @Test func timerEndsAndCanGetFiveMoreMinutes() {
    let context = makeContext()
    context.now = { today(9, 0) }
    let model = ClockModel(context: context)
    model.startTimer(seconds: 1500)
    context.now = { today(9, 24) }
    model.check()
    #expect(context.notices.current == nil)
    #expect(model.countdown?.remaining(at: context.now()) == 60)

    context.now = { today(9, 25) }
    model.check()
    #expect(model.countdown == nil)
    #expect(context.notices.current?.source == "timer")
    #expect(context.notices.current?.title == "Tempo esgotado")
    #expect(context.notices.current?.actions == ["+5 min", "Parar"])
    context.notices.act(0)
    #expect(model.countdown?.remaining(at: context.now()) == 300)
}

@MainActor @Test func stoppedAndPausedTimersStaySilent() {
    let context = makeContext()
    context.now = { today(9, 0) }
    let model = ClockModel(context: context)
    model.startTimer(seconds: 60)
    model.pauseTimer()
    context.now = { today(10, 0) }
    model.check()
    #expect(context.notices.current == nil)
    #expect(model.countdown?.remaining(at: context.now()) == 60)
    model.resumeTimer()
    model.stopTimer()
    context.now = { today(11, 0) }
    model.check()
    #expect(context.notices.current == nil)
    #expect(model.countdown == nil)
}

@MainActor @Test func timerSurvivesReopening() {
    let context = makeContext()
    context.now = { today(9, 0) }
    ClockModel(context: context).startTimer(seconds: 1500)
    context.now = { today(9, 10) }
    #expect(ClockModel(context: context).countdown?.remaining(at: context.now()) == 900)
}

@MainActor @Test func alarmRingsOnce() {
    let context = makeContext()
    context.now = { today(9, 0) }
    let model = ClockModel(context: context)
    #expect(model.alarm == Alarm(hour: 18, minute: 30))
    #expect(!model.isAlarmOn)
    model.setAlarm(hour: 10, minute: 15)
    model.setAlarmOn(true)
    context.now = { today(10, 14) }
    model.check()
    #expect(context.notices.current == nil)
    context.now = { today(10, 15) }
    model.check()
    #expect(context.notices.current?.title == "Alarme")
    #expect(context.notices.current?.detail == "10:15")
    context.notices.dismiss()
    context.now = { today(10, 16) }
    model.check()
    #expect(context.notices.current == nil)
    context.now = { today(10, 15, day: 11) }
    model.check()
    #expect(context.notices.current?.title == "Alarme")
}

@MainActor @Test func alarmIsRememberedAndCanBeTurnedOff() {
    let context = makeContext()
    context.now = { today(9, 0) }
    let model = ClockModel(context: context)
    model.setAlarm(hour: 7, minute: 5)
    model.setAlarmOn(true)
    let reopened = ClockModel(context: context)
    #expect(reopened.alarm == Alarm(hour: 7, minute: 5))
    #expect(reopened.isAlarmOn)
    reopened.setAlarmOn(false)
    context.now = { today(7, 5, day: 11) }
    reopened.check()
    #expect(context.notices.current == nil)
}
