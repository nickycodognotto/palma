import Foundation
import Testing
@testable import SystemStats

@Test func cpuFromTicks() { #expect(Stats.cpu(from: CPUTicks(busy: 100, idle: 900), to: CPUTicks(busy: 150, idle: 1050)) == 0.25); #expect(Stats.cpu(from: CPUTicks(busy: 1, idle: 1), to: CPUTicks(busy: 1, idle: 1)) == 0) }
@Test func countersThatRestart() { #expect(Stats.rate(from: 1000, to: 3000, seconds: 2) == 1000); #expect(Stats.rate(from: 5000, to: 10, seconds: 1) == 0); #expect(Stats.rate(from: 0, to: 10, seconds: 0) == 0) }
@Test func labels() { #expect(Stats.label(bytes: 0) == "0 B"); #expect(Stats.label(bytes: 999) == "999 B"); #expect(Stats.label(bytes: 1_500) == "1,5 KB"); #expect(Stats.label(bytes: 12_340_000) == "12 MB"); #expect(Stats.label(bytes: 8_000_000_000) == "8 GB") }
@Test func readsThisMac() { let s = Stats.sample(); #expect(s.memoryTotal > 1_000_000_000 && s.memoryUsed > 0 && s.memoryUsed <= s.memoryTotal); #expect(s.diskTotal > 0 && s.diskFree <= s.diskTotal); #expect(s.cpu.busy > 0 && s.cpu.idle > 0) }
@Test func diskWarningOnce() { #expect(Stats.diskIsAlmostFull(before: 11_000_000_000, now: 9_900_000_000)); #expect(!Stats.diskIsAlmostFull(before: 9_900_000_000, now: 9_800_000_000)); #expect(!Stats.diskIsAlmostFull(before: 50_000_000_000, now: 40_000_000_000)) }
