---
id: notices
title: "Fila de avisos"
depends_on: []
acceptance:
  - name: "testes de Notices"
    command: scripts/test.sh Notices
    proves:
      - "Um aviso sai sozinho em 5,2 s; pergunta espera a resposta."
      - "O mouse em cima segura o aviso."
      - "Vários prints seguidos viram um aviso só."
      - "Origem desligada nunca aparece."
protected:
  - Packages/Notices/Tests/**
timeout_minutes: 20
verify_timeout_minutes: 5
---
Write the Swift package `Notices` in `Packages/Notices/Sources/Notices/`. `Package.swift` and the tests are there already and are the contract: read them first.
Change nothing outside that folder. Use only Apple frameworks. Everything named below is `public` and `Sendable` where possible.

```swift
struct Notice: Identifiable, Equatable { id, source, title, detail: String; actions: [String]; waitsForAnswer: Bool; group: String?; count: Int
  init(id:source:title:detail:actions: = []:waitsForAnswer: = false:group: = nil) }   // count starts at 1
struct NoticeQueue { init(); var current: Notice? { get }; var muted: Set<String>
  mutating func push(_: Notice, at: Double); tick(at:); dismiss(at:); setHovering(_: Bool, at:); setPaused(_: Bool, at:) }
```
- One notice at a time, in order of arrival, 5.2 s each from the moment it appears. `waitsForAnswer` stays until `dismiss`.
- While hovering nothing leaves; when the pointer goes away the notice stays 1.8 s more.
- A notice with the same `group` as the current one, or one in line, takes its place with `count` + 1; on screen, its time starts again.
- Paused (panel open) holds new notices; they appear when the pause ends. Muted sources are dropped.
