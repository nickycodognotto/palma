import Foundation
import Testing
@testable import Clock

private let t0 = Date(timeIntervalSince1970: 1_800_000_000)
private var cal: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "America/Sao_Paulo")!; return c }
@Test func countsByDate() { let t = Countdown(seconds: 60, startedAt: t0); #expect(t.remaining(at: t0 + 10) == 50); #expect(!t.isDone(at: t0 + 59)); #expect(t.isDone(at: t0 + 60)); #expect(t.remaining(at: t0 + 999) == 0) }
@Test func pauseHoldsTime() { var t = Countdown(seconds: 60, startedAt: t0); t.pause(at: t0 + 10); #expect(t.isPaused); #expect(t.remaining(at: t0 + 500) == 50); t.resume(at: t0 + 500); #expect(t.remaining(at: t0 + 510) == 40) }
@Test func canAddTime() { var t = Countdown(seconds: 60, startedAt: t0); t.add(300); #expect(t.remaining(at: t0) == 360) }
@Test func survivesRestart() throws { var t = Countdown(seconds: 60, startedAt: t0); t.pause(at: t0 + 5); #expect(try JSONDecoder().decode(Countdown.self, from: JSONEncoder().encode(t)) == t) }
@Test func labels() { #expect(Countdown.label(0) == "0:00"); #expect(Countdown.label(59.2) == "1:00"); #expect(Countdown.label(605) == "10:05"); #expect(Countdown.label(3_725) == "1:02:05") }
@Test func alarmTodayOrTomorrow() {
    let now = cal.date(from: DateComponents(year: 2026, month: 12, day: 31, hour: 22, minute: 30))!
    #expect(Alarm(hour: 23, minute: 0).next(after: now, calendar: cal) == cal.date(from: DateComponents(year: 2026, month: 12, day: 31, hour: 23)))
    #expect(Alarm(hour: 7, minute: 15).next(after: now, calendar: cal) == cal.date(from: DateComponents(year: 2027, month: 1, day: 1, hour: 7, minute: 15)))
    #expect(Alarm(hour: 22, minute: 30).next(after: now, calendar: cal) == cal.date(from: DateComponents(year: 2027, month: 1, day: 1, hour: 22, minute: 30)))
}
