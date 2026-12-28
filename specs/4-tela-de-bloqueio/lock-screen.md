---
id: lock-screen
title: "Regras da tela de bloqueio: o que aparece, onde e com que cores"
depends_on: []
acceptance:
  - name: "testes de LockScreen"
    command: scripts/test.sh LockScreen
    proves:
      - "Começa desligada, com o relógio Clássico, e a escolha da pessoa fica fixa."
      - "Relógio, data, capa, fundo e controles podem ser desligados um a um."
      - "Nunca aparecem dois relógios, o nosso e o da Apple."
      - "Mexer no mouse ou digitar abre espaço para a senha; 5 s parado e a música volta."
      - "Nada encosta na senha, em telas pequenas e grandes."
      - "O relógio é legível sobre qualquer capa."
protected:
  - Packages/LockScreen/Tests/**
timeout_minutes: 25
verify_timeout_minutes: 5
---
Write the Swift package `LockScreen` in `Packages/LockScreen/Sources/LockScreen/`. `Package.swift` and the tests are there already and are the contract: read them first.
Change nothing outside that folder. Only Foundation and CoreGraphics: no windows here. Everything named below is `public` and `Sendable`.

```swift
enum ClockStyle: String, Codable, CaseIterable { classic, rounded, thin, wide, tall, terminal, italic, stacked }
enum ClockColor: Codable, Equatable { white, cover, custom(String) }        // "#RRGGBB"
struct LockSettings: Codable, Equatable { init(); isOn, showsClock, showsDate, showsCover, showsBackground, showsControls: Bool
  clockStyle: ClockStyle; clockColor: ClockColor; clockSize: Double
  static func load(from: UserDefaults) -> LockSettings; func save(to: UserDefaults) }
struct LockContent: Equatable { background: Background; clock, date, cover, controls: Bool; enum Background { none, wallpaper, cover }
  init(background:clock:date:cover:controls:); init(_: LockSettings, hasMusic: Bool, hasWallpaper: Bool); var isEmpty: Bool }
struct LockMachine { init(); var phase: Phase { get }; enum Phase { hidden, full, password }
  mutating func locked(at: Double); mutating func unlocked(); mutating func tick(at: Double, idle: Double) }
struct LockLayout { init(width: CGFloat, height: CGFloat); clockTop: CGFloat; cover, controls, password: CGRect }
struct RGB: Equatable { r, g, b: Double; init(_:_:_:); init?(hex: String); func contrast(with: RGB) -> Double }   // 0 to 1; WCAG contrast
struct CoverPalette { init(pixels: [RGB]); top, middle, bottom, tint: RGB }
```
- Settings: JSON under the key `lockScreen`. `isOn` starts false, the rest true; style `classic`, color `white`, size 1, kept between 0.7 and 1.3 when read.
  A missing or unknown value takes its default without losing the others. Broken data gives the defaults.
- Content: off shows nothing. The background is `cover` with music and `showsBackground`; otherwise `wallpaper` when the clock or the date is on and
  the wallpaper can be read; otherwise `none`. Clock and date need a background, because it is what covers the clock of Apple. Cover and controls need music.
- Machine: times in seconds. In `full`, a touch (`idle` under 0.3) opens `password`, but not in the first 1.2 s, when the person is still locking. In `password`,
  `idle` above 5 goes back to `full`. Locking again changes nothing; unlocking always hides.
- Layout: points from the top left. `clockTop` is 7% of the height. The cover is square, centered, starts at 36% of the height, with side 28.4% of it, up to 360, and
  smaller when needed so that the controls end at 80% at most. Controls are 290 by 84, 14 under the cover. `password` is 420 by 230, centered, starting 190 above the bottom edge.
- Palette: from the average color of the cover, keeping its hue. `top` is dark enough for 4.5 of contrast with white and with `tint`, a light version of the color. No pixels gives a neutral dark palette.
