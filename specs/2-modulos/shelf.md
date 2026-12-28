---
id: shelf
title: "Bandeja de arquivos"
depends_on: []
acceptance:
  - name: "testes de Shelf"
    command: scripts/test.sh Shelf
    proves:
      - "Guarda atalhos, sem limite: tirar da bandeja nunca apaga o arquivo."
      - "Acha o arquivo mesmo depois de renomeado."
      - "Reconhece prints da tela em português e em inglês."
protected:
  - Packages/Shelf/Tests/**
timeout_minutes: 20
verify_timeout_minutes: 5
---
Write the Swift package `Shelf` in `Packages/Shelf/Sources/Shelf/`. `Package.swift` and the tests are there already and are the contract: read them first.
Change nothing outside that folder. Use only Apple frameworks. Everything named below is `public` and `Sendable` where possible.

```swift
final class Shelf { init(store: URL); var files: [URL] { get }; func add(_: [URL]); func remove(_: URL); func refresh() }
enum Screenshots { static func isScreenshot(fileName: String) -> Bool }
```
- Save a JSON list of bookmark data (`URL.bookmarkData()`) in `store`, so that a renamed or moved file is found again. Never copy, move or delete the file itself.
- Newest first; adding a file again brings it to the top. Files that no longer exist leave on `init` and on `refresh`. A broken store starts empty.
- Compare and return URLs with symbolic links resolved.
- Screenshots: `.png` names that begin with "Captura de Tela ", "Screenshot " or "Screen Shot ". Names that begin with a dot are temporary and do not count.
