---
id: clock
title: "Timer e alarme"
depends_on: []
acceptance:
  - name: "testes de Clock"
    command: scripts/test.sh Clock
    proves:
      - "O timer continua certo depois de o Mac dormir ou o app reabrir."
      - "Pausar guarda o tempo que falta."
      - "O alarme toca hoje ou, se a hora já passou, amanhã."
protected:
  - Packages/Clock/Tests/**
timeout_minutes: 20
verify_timeout_minutes: 5
---
Write the Swift package `Clock` in `Packages/Clock/Sources/Clock/`. `Package.swift` and the tests are there already and are the contract: read them first.
Change nothing outside that folder. Use only Apple frameworks. Everything named below is `public` and `Sendable` where possible.

```swift
struct Countdown: Equatable, Codable { init(seconds: Double, startedAt: Date); var isPaused: Bool { get }; func remaining(at: Date) -> Double; func isDone(at: Date) -> Bool
  mutating func pause(at: Date); mutating func resume(at: Date); mutating func add(_: Double); static func label(_: Double) -> String }
struct Alarm: Equatable, Codable { hour, minute: Int; init(hour:minute:); func next(after: Date, calendar: Calendar) -> Date }
```
- Keep the end date, never a counter. `remaining` never goes under 0.
- `label` rounds seconds up: 59.2 is `1:00`, 605 is `10:05`, 3725 is `1:02:05`.
- An alarm for exactly now is for tomorrow.
