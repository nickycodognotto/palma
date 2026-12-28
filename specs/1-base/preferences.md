---
id: preferences
title: "Abas, ordem e o que fica ligado"
depends_on: []
acceptance:
  - name: "testes de Preferences"
    command: scripts/test.sh Preferences
    proves:
      - "A ordem e as abas escondidas continuam iguais depois de reabrir o app."
      - "A última aba visível não pode ser escondida."
      - "Se a aba salva for escondida, o app abre na primeira."
protected:
  - Packages/Preferences/Tests/**
timeout_minutes: 20
verify_timeout_minutes: 5
---
Write the Swift package `Preferences` in `Packages/Preferences/Sources/Preferences/`. `Package.swift` and the tests are there already and are the contract: read them first.
Change nothing outside that folder. Use only Apple frameworks. Everything named below is `public` and `Sendable` where possible.

```swift
enum Tab: String, CaseIterable { home, agents, tray, notes, coffee, terminal, dev, sound, system }
enum Feature: String, CaseIterable { closedMusic, closedTimer, closedAgents, closedCoffee, noticeClaude, noticeCodex, noticeOcttum, noticeTimer,
  noticeCoffee, noticeCommand, noticeLongCommand, noticeBattery, noticeSystem, noticeGitHub, noticeCapsLock, openOnHover, volumeInNotch, screenshotsInTray }
final class Preferences { init(store: UserDefaults); var allTabs: [Tab] { get }; var visibleTabs: [Tab] { get }; var lastTab: Tab { get set }
  func move(_: Tab, by: Int); @discardableResult func setVisible(_: Bool, for: Tab) -> Bool
  func isOn(_: Feature) -> Bool; func set(_: Feature, on: Bool) }
```
- Keys: `tabs.order`, `tabs.hidden` (lists of raw values), `tabs.last`, `feature.<name>`. Every feature starts on.
- Unknown saved tabs are ignored; tabs missing from the saved order go to the end, in the order of the enum.
- `setVisible` returns false, and changes nothing, when it would hide the last visible tab. A move past either end does nothing.
