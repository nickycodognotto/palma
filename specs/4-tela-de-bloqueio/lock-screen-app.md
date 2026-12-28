---
id: lock-screen-app
title: "Tela de bloqueio no app, com escolha de relógio nos Ajustes"
depends_on: [lock-screen]
acceptance:
  - name: "desenho da tela de bloqueio"
    command: scripts/check-lock.sh
    proves:
      - "Com música, as cores da capa cobrem a tela toda."
      - "Ao digitar a senha, abre só um espaço suave no lugar dela, ainda com a cor da capa."
      - "Desligada, não desenha nada."
  - name: "o app continua funcionando"
    command: scripts/check-app.sh
    proves:
      - "O notch mantém os tamanhos combinados."
protected:
  - scripts/**
  - docs/estudos/**
timeout_minutes: 45
verify_timeout_minutes: 15
---
Add the lock screen to the app, in `Sources/Palma/LockScreen/`. Add the package `LockScreen` to the root `Package.swift`. The package decides what appears, where, when and in which colors: do not repeat its rules.

`docs/estudos/tela-de-bloqueio.swift` is a study that worked on a real Mac with macOS 26.6: windows, SkyLight, locking and the look approved by the user. Follow its way of doing it, and write clean code for the app. Read also the section "Tela de bloqueio" of `docs/MODELO.md`.

Windows:
- `com.apple.screenIsLocked` and `com.apple.screenIsUnlocked` from `DistributedNotificationCenter` show and remove the windows, only on the main screen. Create nothing when the feature is off or `LockContent.isEmpty`.
- One panel for the picture, which ignores the mouse, and a small one for the controls, which takes clicks. Neither can become key or main: the password always gets the keyboard.
- SkyLight through `dlopen` and `dlsym`, in one file: a space at level 400 holds the windows. If anything is missing or fails, show nothing and leave the screen of Apple. Never crash.
- `idle` comes from `CGEventSource.secondsSinceLastEventType`. The timer runs only while the screen is locked, and stops with the display asleep.

Look:
- The background covers the whole screen in a gradient of `CoverPalette`, or is the wallpaper read with `NSWorkspace.desktopImageURL`. In the `password` phase a blurred ellipse in `LockLayout.password` opens to 52%, and the cover shrinks a little. The clock stays.
- Spring of 0.42 and 1.00 between phases; no movement with Reduce Motion.
- Date and time follow the language and the 12 or 24 hours of the Mac. Styles: classic is serif semibold; rounded is rounded bold; thin; wide is expanded heavy; tall is compressed bold; terminal is monospaced; italic is serif italic; stacked shows hours over minutes, small enough to stay above the cover.

Music: a protocol `LockMusic` with the current title, artist, cover and playing state, and play or pause, next and previous. The real player comes in another plan, so the app starts with one that has no music. Do not show an example song in the real app.

Settings: a section "Tela de bloqueio" with the main switch; switches for clock, date, cover, background and controls; the clock styles as pictures to choose from; size and color (white, color of the cover or another); and a live preview with an example song. Under the switch, say in Portuguese that it uses an internal part of macOS and can stop working after an update. Texts in Portuguese, with VoiceOver labels.

Privacy: this screen never shows notes, copied items, files, terminal or the text of notices.

`Palma --render-lock <folder>` writes `full.png`, `password.png` and `off.png` with `ImageRenderer`, scale 1, 1408 by 881, keeping transparency, and quits without opening windows. The first two use the default settings turned on and an example song; the last uses them turned off. Never lock the screen or show windows above it while testing.
