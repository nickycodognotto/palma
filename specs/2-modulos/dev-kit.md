---
id: dev-kit
title: "Contas da aba Dev"
depends_on: []
acceptance:
  - name: "testes de DevKit"
    command: scripts/test.sh DevKit
    proves:
      - "O JSON arrumado mantém a ordem e os números exatamente como vieram."
      - "Converte Base64, cor e data nos dois sentidos."
      - "Lista portas, estado dos projetos e PRs, e só avisa quando um PR muda."
protected:
  - Packages/DevKit/Tests/**
timeout_minutes: 20
verify_timeout_minutes: 5
---
Write the Swift package `DevKit` in `Packages/DevKit/Sources/DevKit/`. `Package.swift` and the tests are there already and are the contract: read them first.
Change nothing outside that folder. Use only Apple frameworks. Everything named below is `public` and `Sendable` where possible.

Only text in and out: the app runs `lsof`, `git` and `gh` and hands over what they print.

```swift
enum Converter { static func json(_: String) throws -> String; base64(_: String) -> String; uuid() -> String; color(_: String) throws -> String; date(_: String, zone: TimeZone) throws -> String }
struct OpenPort { port: Int; pid: Int32; process: String }          enum PortList { static func parse(lsof: String) -> [OpenPort] }
struct ProjectStatus { branch: String; changes, ahead, behind: Int; static func parse(_: String) -> ProjectStatus }
struct PullRequest { number: Int; title, url: String; state: State; enum State { failing, ready, running, waiting, draft }
  static func parse(gh: Data) throws -> [PullRequest]; static func news(from: [PullRequest], to: [PullRequest]) -> [PullRequest] }
```
All are Equatable structs with public memberwise inits.
- `json`: 2 spaces, `"key": value`, empty `[]` and `{}` on one line. Work on the text: keep key order, digits (`1.10`, long ids) and escapes. Invalid JSON throws, also a comma before a closing bracket, which Foundation may accept.
- `base64`: decodes when the text is valid Base64 of readable UTF-8, otherwise encodes.
- `color`: `#RRGGBB` or `#RGB`, `#` optional, to `rgb(r, g, b)`; and back to `#RRGGBB` in capitals. `date`: seconds or milliseconds to ISO 8601, and back to seconds.
- `lsof -nP -iTCP -sTCP:LISTEN -FpcnT` prints lines that begin with p (pid), c (process) and n (address, port after the last colon). Sort by port, without repeating.
- `git status --porcelain=v2 --branch`: a detached branch shows the first 7 characters of the commit.
- `gh pr list --json number,title,url,isDraft,reviewDecision,statusCheckRollup`. Failing: a check with FAILURE, ERROR or TIMED_OUT. Then draft; running: a check with no conclusion yet (a check with `state` SUCCESS is complete); ready: APPROVED; otherwise waiting.
- `news`: requests already known that changed to failing or ready.
