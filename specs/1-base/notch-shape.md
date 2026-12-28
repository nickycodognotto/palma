---
id: notch-shape
title: "Formato do notch e animações aprovadas"
depends_on: []
acceptance:
  - name: "testes de NotchUI"
    command: scripts/test.sh NotchUI
    proves:
      - "As curvas de cima encostam na borda da tela, e os cantos de baixo são redondos."
      - "As quatro animações usam os valores que o Nícolas aprovou."
      - "Com \"Reduzir movimento\" ligado, não há animação."
protected:
  - Packages/NotchUI/Tests/**
timeout_minutes: 20
verify_timeout_minutes: 5
---
Write the Swift package `NotchUI` in `Packages/NotchUI/Sources/NotchUI/`. `Package.swift` and the tests are there already and are the contract: read them first.
Change nothing outside that folder. Use only Apple frameworks. Everything named below is `public` and `Sendable` where possible.

```swift
struct NotchShape: Shape { var topRadius, bottomRadius: CGFloat; init(topRadius:bottomRadius:) }   // animatableData: AnimatablePair(top, bottom)
struct Spring: Equatable { response, damping: Double; init(response:damping:); func animation(reduceMotion: Bool) -> Animation? }
enum Motion { static let open, close, notice, tab: Spring }
```
- The body of the shape is the given rectangle. The top curves are concave and reach `topRadius` outside it on each side, touching the top
  edge, like the real notch. The bottom corners are convex. Reduce both radii when the rectangle is too small for them.
- Springs (response, damping): open 0.25, 1.00; close 0.20, 1.00; notice 0.58, 0.68; tab 0.42, 1.00.
- `animation` gives `.spring(response:dampingFraction:)`, or nil when `reduceMotion` is true.
