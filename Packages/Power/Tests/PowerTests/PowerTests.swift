import Foundation
import Testing
@testable import Power

private func b(_ p: Int, plugged: Bool = false, low: Bool = false, full: Int? = nil) -> Battery { Battery(percent: p, isPlugged: plugged, isLowPower: low, minutesToFull: full) }
@Test func coffeeArguments() { #expect(Coffee.arguments(seconds: 900, displayMaySleep: false, pid: 42) == ["-i", "-d", "-t", "900", "-w", "42"]); #expect(Coffee.arguments(seconds: nil, displayMaySleep: true, pid: 42) == ["-i", "-w", "42"]) }
@Test func coffeeChoices() { #expect(Coffee.Choice.allCases.map(\.seconds) == [900, 1800, 3600, 7200, 18000, nil, nil]); #expect(Coffee.Choice.allCases.last == .untilAgentsFinish) }
@Test func plugEvents() { #expect(Battery.news(from: b(50), to: b(50, plugged: true, full: 40)) == [.plugged(minutesToFull: 40)]); #expect(Battery.news(from: b(50, plugged: true), to: b(50)) == [.unplugged]); #expect(Battery.news(from: b(50), to: b(49)).isEmpty) }
@Test func lowBatteryOnce() { #expect(Battery.news(from: b(21), to: b(20)) == [.low]); #expect(Battery.news(from: b(20), to: b(19)).isEmpty); #expect(Battery.news(from: b(23), to: b(18)) == [.low]); #expect(Battery.news(from: b(21, plugged: true), to: b(20, plugged: true)).isEmpty) }
@Test func lowPowerMode() { #expect(Battery.news(from: b(50), to: b(50, low: true)) == [.lowPower(true)]); #expect(Battery.news(from: b(50, low: true), to: b(50)) == [.lowPower(false)]) }
@Test func colors() { #expect(b(80).tint == .normal); #expect(b(20).tint == .red); #expect(b(15, plugged: true).tint == .green); #expect(b(50, low: true).tint == .yellow); #expect(b(10, low: true).tint == .red) }
