---
id: now-playing
title: "Música que está tocando"
depends_on: []
acceptance:
  - name: "testes de NowPlaying"
    command: scripts/test.sh NowPlaying
    proves:
      - "O tempo da faixa anda sozinho enquanto toca e para na pausa."
      - "Fechar o player mantém a última faixa na tela."
      - "Linhas estragadas são ignoradas."
protected:
  - Packages/NowPlaying/Tests/**
timeout_minutes: 20
verify_timeout_minutes: 5
---
Write the Swift package `NowPlaying` in `Packages/NowPlaying/Sources/NowPlaying/`. `Package.swift` and the tests are there already and are the contract: read them first.
Change nothing outside that folder. Use only Apple frameworks. Everything named below is `public` and `Sendable` where possible.

Reads the lines that `mediaremote-adapter` prints in stream mode. This task does not install or run it.

```swift
struct Track: Equatable { title, artist, album, app: String; isPlaying: Bool; duration: Double?; artwork: Data?; func elapsed(at: Date) -> Double }
struct TrackReader { init(); var track: Track? { get }; mutating func read(line: String) }
```
- A line is `{"type":"data","diff":Bool,"payload":{…}}`, with title, artist, album, playing, duration, elapsedTime, timestamp (ISO 8601), bundleIdentifier (`app`) and artworkData (Base64).
- `diff: true` changes only the fields that came, and null clears one. `diff: false` replaces all.
- Without a title, keep the last track, not playing. Missing texts are empty. `elapsed` adds the time since `timestamp` while playing, never past `duration`.
