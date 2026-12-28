---
id: power
title: "Café e bateria"
depends_on: []
acceptance:
  - name: "testes de Power"
    command: scripts/test.sh Power
    proves:
      - "O Mac volta a dormir sozinho se o Palma fechar."
      - "O aviso de 20% aparece uma vez só, e nunca na tomada."
      - "A bateria tem a cor certa em cada situação."
protected:
  - Packages/Power/Tests/**
timeout_minutes: 20
verify_timeout_minutes: 5
---
Write the Swift package `Power` in `Packages/Power/Sources/Power/`. `Package.swift` and the tests are there already and are the contract: read them first.
Change nothing outside that folder. Use only Apple frameworks. Everything named below is `public` and `Sendable` where possible.

```swift
enum Coffee { enum Choice: String, CaseIterable { m15, m30, h1, h2, h5, noLimit, untilAgentsFinish; var seconds: Int? }
  static func arguments(seconds: Int?, displayMaySleep: Bool, pid: Int32) -> [String] }
struct Battery: Equatable { percent: Int; isPlugged, isLowPower: Bool; minutesToFull: Int?; init(percent:isPlugged:isLowPower:minutesToFull:); var tint: Tint
  enum Tint { normal, green, yellow, red }; enum News: Equatable { plugged(minutesToFull: Int?), unplugged, low, lowPower(Bool) }
  static func news(from: Battery, to: Battery) -> [News] }
```
- Arguments for `/usr/bin/caffeinate`, in this order: `-i`, `-d` unless the display may sleep, `-t <seconds>` when there is a limit, `-w <pid>`. `-w` ends it with the app.
- Tint: green when plugged, then red up to 20%, then yellow in low power mode.
- News in the order plug, low, low power. `low` only when it crosses from above 20 to 20 or less, unplugged.
