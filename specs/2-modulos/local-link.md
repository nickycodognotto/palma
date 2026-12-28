---
id: local-link
title: "Comando para outros programas avisarem o Palma"
depends_on: []
acceptance:
  - name: "testes de LocalLink"
    command: scripts/test.sh LocalLink
    proves:
      - "O comando `palma notify \"Pronto\"` chega ao app."
      - "Mensagem estragada não derruba o app."
      - "Com o app fechado, o comando falha em menos de 1 s e não trava quem chamou."
protected:
  - Packages/LocalLink/Tests/**
timeout_minutes: 20
verify_timeout_minutes: 5
---
Write the Swift package `LocalLink` in `Packages/LocalLink/Sources/LocalLink/`. `Package.swift` and the tests are there already and are the contract: read them first.
Change nothing outside that folder. Use only Apple frameworks. Everything named below is `public` and `Sendable` where possible.

A Unix socket on this Mac only, with no network. Use POSIX calls (`socket`, `bind`, `accept`).

```swift
enum Command: Equatable, Codable { case notify(title: String, detail: String, source: String); case hook(agent: String, payload: Data)
  static func parse(_: [String]) throws -> Command }
final class Server { init(path: String, onCommand: @escaping @Sendable (Command) -> Void) throws; func stop() }
enum Client { static func send(_: Command, to: String) throws; static func sendRaw(_: Data, to: String) throws }
```
- `notify <title> [--detail x] [--source y]`: detail starts empty, source starts as `palma`. `hook claude|codex [json]`: without JSON the payload
  is empty, and the program reads it from standard input. Anything else throws.
- One connection carries one JSON message and closes. The server listens on its own thread, accepts up to 4 MB, and ignores what it cannot read.
- The file has permission 0600 from the moment it exists. An old file at the path is replaced, and `stop` removes it. Writing to a closed socket must not kill the program.
