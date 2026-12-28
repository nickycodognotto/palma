---
id: system-stats
title: "CPU, memória, disco e rede"
depends_on: []
acceptance:
  - name: "testes de SystemStats"
    command: scripts/test.sh SystemStats
    proves:
      - "Lê os números deste Mac sem pedir permissão."
      - "Contadores que recomeçam não viram números absurdos."
      - "Avisa uma vez quando sobram menos de 10 GB."
protected:
  - Packages/SystemStats/Tests/**
timeout_minutes: 20
verify_timeout_minutes: 5
---
Write the Swift package `SystemStats` in `Packages/SystemStats/Sources/SystemStats/`. `Package.swift` and the tests are there already and are the contract: read them first.
Change nothing outside that folder. Use only Apple frameworks. Everything named below is `public` and `Sendable` where possible.

```swift
struct CPUTicks { busy, idle: UInt64 }
struct Sample { cpu: CPUTicks; memoryUsed, memoryTotal, diskFree, diskTotal, received, sent: UInt64 }
enum Stats { static func sample() -> Sample; cpu(from: CPUTicks, to: CPUTicks) -> Double  /* 0 to 1 */; rate(from: UInt64, to: UInt64, seconds: Double) -> Double
  label(bytes: UInt64) -> String; diskIsAlmostFull(before: UInt64, now: UInt64) -> Bool }
```
- Sources: `host_statistics`, `host_statistics64` (active + wired + compressed), the file system of `/`, and `getifaddrs` for interfaces that begin with `en`. No external commands.
- `rate` is 0 when the counter went back or no time passed.
- Labels count by 1000, with one decimal and a comma under 10 (`1,5 KB`), no `,0`, and whole numbers from 10 on (`12 MB`).
- Almost full: crossed from 10 GB or more to less.
