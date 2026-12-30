---
id: music
title: "Música que está tocando, de qualquer player"
depends_on: [base]
acceptance:
  - name: "testes da música"
    command: bash scripts/test-app.sh Music
    proves:
      - "A faixa, o artista e a pausa chegam à tela, e a última faixa continua visível depois que o player fecha."
      - "Tocar, pausar, próxima e anterior mandam o comando certo."
      - "A tela de bloqueio recebe a mesma música."
  - name: "leitor de música dentro do app"
    command: bash scripts/check-adapter.sh
    proves:
      - "O Palma.app leva o mediaremote-adapter e a licença dele."
      - "Funciona em Mac com Apple Silicon e com Intel."
protected:
  - Tests/App/Music/**
  - scripts/test-app.sh
  - scripts/check-adapter.sh
timeout_minutes: 75
verify_timeout_minutes: 25
---
Mostre e controle a música que está tocando em qualquer player. Leia `CLAUDE.md`, `docs/MODELO.md` e, em `docs/prototipo/index.html`, `V.home`, `#music` e `.ctl`.

Mude só `Sources/Palma/Features/Music/`, `Vendor/mediaremote-adapter/`, `scripts/bundle.sh`, um novo `scripts/build-adapter.sh` e, em `Sources/Palma/LockScreen/LockMusic.swift`, apenas a remoção de `NoMusic` se ninguém mais o usa. O `LockController` já recebe `features.music`.

## O adaptador
A pessoa aprovou incluir `https://github.com/ungive/mediaremote-adapter`. É a única dependência externa permitida.
- Leia a licença do projeto primeiro. Se ela não permitir distribuição dentro de um app MIT, pare e explique, sem incluir nada. Não copie código de projetos GPL.
- Copie para `Vendor/mediaremote-adapter/` o código-fonte necessário de uma versão fixa, sem mudanças, com o `LICENSE` e um `README.md` curto em português que diga a origem, a versão e o commit.
- `scripts/build-adapter.sh` compila o framework para arm64 e x86_64 só com as Command Line Tools (`clang`), sem exigir CMake nem Xcode, com destino macOS 14.4. Confira no projeto original quais arquivos, opções e estrutura de framework ele usa. O resultado fica em `.build/`, nunca no git.
- `scripts/bundle.sh` coloca em `Contents/Resources/mediaremote-adapter/`: `mediaremote-adapter.pl`, `MediaRemoteAdapter.framework` e `LICENSE`. Assine o framework antes do app.
- Confira no README do projeto como usar `stream` e `send`. O app roda `/usr/bin/perl <script> <caminho do framework> stream`. Fora do `.app`, use o que estiver em `.build/`; se não existir, a aba apenas fica sem música.

## O modelo
```swift
enum MusicCommand: Int, Sendable { case toggle = 2, next = 4, previous = 5 }   // números do MediaRemote

final class MusicModel: ObservableObject, LockMusic {
    @Published private(set) var playing: Track?     // do pacote NowPlaying; a última faixa, mesmo parada
    var send: (MusicCommand) -> Void                // os testes trocam; o normal roda `send` do adaptador
    func read(line: String)                         // uma linha do stream, por TrackReader
    var track: LockTrack? { get }                   // LockMusic
    var onChange: () -> Void
    func playPause(); func next(); func previous()
}
```
- `start()` abre o processo e lê a saída conforme chega, sem timer e fora da thread principal. Junte pedaços até o fim da linha: a capa vem em Base64 e uma linha pode ter megabytes. Se o processo cair, tente de novo com espera crescente, até 1 minuto. Encerre-o ao sair do app.
- Decodifique a capa uma vez por faixa e guarde o `LockTrack` pronto. Chame `onChange` em cada mudança.

## `MusicCard(model:)`
Capa, título, artista, anterior, tocar ou pausar, próxima, tempo, barra e duração. Pausada, a capa encolhe e perde cor. Com o player fechado, continua a última faixa. Sem nenhuma faixa, `Nada tocando`, com os controles desligados. O tempo anda com `TimelineView` só enquanto toca, e a posição vem de `Track.elapsed(at:)`; sem duração, esconda a barra. Os textos longos terminam em reticências. Botões com nome para o VoiceOver.
