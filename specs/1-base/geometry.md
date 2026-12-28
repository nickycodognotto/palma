---
id: geometry
title: "Tamanho e lugar do notch em qualquer Mac"
depends_on: []
acceptance:
  - name: "testes de Geometry"
    command: scripts/test.sh Geometry
    proves:
      - "No Mac com notch, usa o tamanho real."
      - "No Mac sem notch, segue a barra de menu; com ela escondida, usa 28 px e nunca some."
      - "O painel aberto fica no centro e cabe em telas estreitas."
protected:
  - Packages/Geometry/Tests/**
timeout_minutes: 20
verify_timeout_minutes: 5
---
Write the Swift package `Geometry` in `Packages/Geometry/Sources/Geometry/`. `Package.swift` and the tests are there already and are the contract: read them first.
Change nothing outside that folder. Use only Apple frameworks. Everything named below is `public` and `Sendable` where possible.

Pure arithmetic, in points, with no AppKit. `x` is the left edge on the screen; every frame is centered and touches the top.

```swift
struct ScreenInfo { width, height: Double; notchWidth: Double?; notchHeight, menuBarHeight: Double }  // memberwise public init, var fields
struct NotchFrame { x, width, height: Double }
enum NotchGeometry {
  static func closed(on: ScreenInfo) -> NotchFrame
  static func activity(on: ScreenInfo) -> NotchFrame
  static func open(on: ScreenInfo, contentHeight: Double) -> NotchFrame
}
```
- `closed`: real notch size if `notchWidth` exists. Otherwise 150 wide and as tall as the menu bar, or 28 when `menuBarHeight` is 0.
- `activity`: `closed` plus 60 on each side.
- `open`: 710 wide, but at least 14 free on each side of the screen.
