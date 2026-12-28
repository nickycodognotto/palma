---
id: agent-link
title: "Ligação com Claude Code e Codex"
depends_on: []
acceptance:
  - name: "testes de AgentLink"
    command: scripts/test.sh AgentLink
    proves:
      - "Entende quando o agente trabalha, espera, termina ou fecha."
      - "Instalar o aviso no Claude Code mantém as configurações da pessoa; remover devolve como estava."
      - "Configuração quebrada nunca é substituída."
protected:
  - Packages/AgentLink/Tests/**
timeout_minutes: 20
verify_timeout_minutes: 5
---
Write the Swift package `AgentLink` in `Packages/AgentLink/Sources/AgentLink/`. `Package.swift` and the tests are there already and are the contract: read them first.
Change nothing outside that folder. Use only Apple frameworks. Everything named below is `public` and `Sendable` where possible.

```swift
enum AgentSource: String, Codable { claude, codex, octtum }    enum AgentState: String, Codable { working, waiting, finished, ended }
struct AgentEvent: Equatable, Codable { source; session, project: String; state; message: String; init(source:session:project:state:message:) }
enum AgentParser { static func claude(_: Data) -> AgentEvent?; static func codex(_: Data) -> AgentEvent? }
enum ClaudeSettings { static func install(in: Data?, command: String) throws -> Data; static func remove(from: Data, command: String) throws -> Data }
struct AgentBoard { init(); var sessions: [AgentEvent] { get }; var isWorking: Bool { get }; mutating func apply(_: AgentEvent) }
```
- Claude Code sends JSON with `session_id`, `cwd`, `hook_event_name` and sometimes `message`. UserPromptSubmit is working, Notification waiting,
  Stop finished, SessionEnd ended; anything else is nil. `project` is the last part of `cwd`. Unknown fields are ignored.
- Codex sends `type: agent-turn-complete`, `thread-id`, `cwd`, `last-assistant-message`: finished. Other types are nil.
- `install` adds `{"hooks":[{"type":"command","command":<command>}]}` to those four events of `settings.json`, once, and keeps everything else.
  `remove` takes out only that command, and the lists it leaves empty. Text that is not a JSON object throws. These functions never touch the disk.
- `apply` replaces the state of a session, `ended` removes it. Order: waiting, working, finished; the most recent first in each.
