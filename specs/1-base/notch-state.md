---
id: notch-state
title: "Quando o notch abre, fecha e mostra cada coisa"
depends_on: []
acceptance:
  - name: "testes de NotchState"
    command: scripts/test.sh NotchState
    proves:
      - "Abre 0,14 s depois que o mouse chega e fecha 0,7 s depois que sai."
      - "Texto sendo digitado segura o painel aberto."
      - "Avisos e arquivos arrastados nunca mudam a aba salva."
      - "Caps Lock fica até ser desligado, e volta depois de outro aviso."
protected:
  - Packages/NotchState/Tests/**
timeout_minutes: 20
verify_timeout_minutes: 5
---
Write the Swift package `NotchState` in `Packages/NotchState/Sources/NotchState/`. `Package.swift` and the tests are there already and are the contract: read them first.
Change nothing outside that folder. Use only Apple frameworks. Everything named below is `public` and `Sendable` where possible.

A value type without timers: the app calls `tick(at:)` and `handle(_:at:)` with a time in seconds.

```swift
enum NotchMode { rest, activity, capsLock, volume, notice, drop, open }
enum NotchEvent { pointerEntered, pointerExited, dragBegan, dragEnded, noticeShown, noticeEnded, volumeChanged, escape,
                  capsLock(Bool), activity(Bool), typing(Bool), selectTab(String) }
struct NotchMachine { init(tab: String); var tab: String { get }; var mode: NotchMode { get }
                      mutating func handle(_: NotchEvent, at: Double); mutating func tick(at: Double) }
```
- Priority, highest first: drop, notice, volume, open, capsLock, activity, rest.
- The pointer opens the panel after 0.14 s, and leaving closes it after 0.7 s. Coming back cancels the closing. Escape closes at once.
- A notice or a drag cancels a pending opening. A pointer that arrives during a notice does not open the panel.
- When a notice ends, the panel comes back if it was open and the pointer is still inside.
- Volume lasts 1.7 s from the last change and closes the panel. A drag closes it too.
- `typing(true)` blocks closing by pointer; `typing(false)` with the pointer outside starts the 0.7 s.
