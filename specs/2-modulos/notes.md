---
id: notes
title: "Notas no Obsidian"
depends_on: []
acceptance:
  - name: "testes de Notes"
    command: scripts/test.sh Notes
    proves:
      - "A nota entra no fim, com a data, sem mexer no que já existe."
      - "Se a nota não puder ser lida, nada é gravado."
      - "A lista de destinos ignora pastas ocultas."
protected:
  - Packages/Notes/Tests/**
timeout_minutes: 20
verify_timeout_minutes: 5
---
Write the Swift package `Notes` in `Packages/Notes/Sources/Notes/`. `Package.swift` and the tests are there already and are the contract: read them first.
Change nothing outside that folder. Use only Apple frameworks. Everything named below is `public` and `Sendable` where possible.

```swift
enum NoteWriter { static func append(_: String, to: URL, at: Date) throws; static func notes(in: URL) -> [String] }
```
- Adds `- AAAA-MM-DD: text` and a line break at the end, first closing the last line if needed. More lines of the text are indented by 2 spaces.
- Creates the note, but not a missing folder: that throws. Blank text throws. A file that is not UTF-8 throws and stays the same. Write atomically.
- `notes` lists `.md` paths relative to the vault, sorted, without anything inside folders that begin with a dot.
