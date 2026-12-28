---
id: app-shell
title: "Primeiro app de verdade: notch que abre, fecha e troca de aba"
depends_on: [geometry, notch-state, preferences, notch-shape]
acceptance:
  - name: "app compila e desenha"
    command: scripts/check-app.sh
    proves:
      - "O app compila sem o Xcode."
      - "Fechado e com atividade, tem a altura e a largura combinadas."
      - "Aberto, tem 710 px de largura e altura baixa."
  - name: "app empacotado"
    command: scripts/bundle.sh
    proves:
      - "Gera um Palma.app que abre neste Mac."
protected:
  - scripts/**
timeout_minutes: 45
verify_timeout_minutes: 15
---
Create the root `Package.swift` (product and executable target `Palma`, macOS 14.4, Swift 5 language mode, the four packages above by local path) and `Sources/Palma/`.
Read `docs/MODELO.md`, and use `docs/prototipo/index.html` as the reference for look and behavior. The texts of the interface are in Portuguese.

Build:
- One borderless, transparent, non-activating `NSPanel` per screen, above the menu bar, on all spaces and over full screen. The part around the shape lets clicks through. Follow screens that are plugged, removed or resized.
- `ScreenInfo` from `NSScreen`: the real notch through `auxiliaryTopLeftArea`, `auxiliaryTopRightArea` and `safeAreaInsets`; menu bar height 0 when it hides itself.
- A single view that changes shape between the modes of `NotchMachine`, with `NotchShape` and `Motion`. Respect Reduce Motion. A timer runs only while something is pending: at rest the app uses no CPU.
- The open panel: icons of the visible tabs, time and battery symbol at the top, and a placeholder with the name of each tab. Clock only when open. Remember the last tab. The Caps Lock key drives `.capsLock`.
- A Settings window of the app itself: order and visibility of tabs, and the switches of `Preferences`. A menu bar icon opens it and quits.
- VoiceOver labels on every button; Escape closes.
- `Palma --render <folder>` writes `rest.png`, `activity.png` and `open.png` with `ImageRenderer` at scale 1 and quits, without opening windows. Use a Mac without notch and with the menu bar hidden (1408 by 881). Each picture is exactly the frame from `NotchGeometry`; the curves outside it are cut.

Each tab lives in its own file in `Sources/Palma/Tabs/`, so later tasks can fill them at the same time. Do not add the features of the tabs now.
