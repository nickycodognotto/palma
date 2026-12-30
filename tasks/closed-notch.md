---
id: closed-notch
title: "O que aparece com o notch fechado"
depends_on: [music, clock, agents, coffee]
acceptance:
  - name: "testes do notch fechado"
    command: bash scripts/test-app.sh Closed
    proves:
      - "Música, timer, agentes e café aparecem nas laterais, na ordem do protótipo."
      - "O que foi desligado nos Ajustes não aparece, e sem nada acontecendo o notch volta ao repouso."
      - "Mudar o volume do Mac mostra o nível no notch, se a opção estiver ligada."
protected:
  - Tests/App/Closed/**
  - scripts/test-app.sh
timeout_minutes: 60
verify_timeout_minutes: 20
---
Mostre a atividade nas laterais do notch fechado e o volume do Mac. Leia `CLAUDE.md`, `docs/MODELO.md` e, em `docs/prototipo/index.html`, `#compact`, `compact`, `CP`, `.eq`, `.spin` e `#hud`.

Mude só `Sources/Palma/Features/Closed/`. Os modelos de música, timer, agentes e café já existem em `Sources/Palma/Features/`, e as ligações com o `NotchController` também.

## Atividade
```swift
struct ActivityContent: Equatable {
    enum Mark: Equatable { case music, agent(AgentSource), timer }
    enum Side: Equatable { case timer, working, playing, coffee }
    var mark: Mark?          // esquerda
    var showsCup: Bool       // esquerda, depois da marca
    var side: Side?          // direita
}
final class ActivityModel: ObservableObject {
    @Published private(set) var content: ActivityContent?     // nil sem atividade
    var onChange: (Bool) -> Void                              // há ou não atividade, só quando muda
    func refresh()                                            // relê os modelos e os Ajustes
}
```
- Conta como atividade: música tocando (`music.playing?.isPlaying`), timer existente, agente trabalhando e café ligado, cada um só se estiver ligado em `context.preferences` (`closedMusic`, `closedTimer`, `closedAgents`, `closedCoffee`).
- Marca: música, senão o agente, senão o timer. Direita: timer, senão agente trabalhando, senão música, senão café. A xícara aparece sempre que o café conta.
- `start()` observa os quatro modelos e chama `refresh` depois que eles mudam. `objectWillChange` chega antes da mudança: espere a próxima volta do `RunLoop`.

`ActivityView(features:)` cabe na altura do notch fechado (de 25 a 38 pt) e em 60 pt de cada lado, sem nada atrás do notch real. Esquerda: capa ou `SourceMark` e `CoffeeCup`. Direita: tempo do timer com `Countdown.label`, encolhendo se for longo; círculo girando na cor do agente; barrinhas da música; ou `coffee.remainingLabel`.
- Barrinhas e círculo usam animação do Core Animation, para não redesenhar a tela pelo app, e param com "Reduzir movimento". O timer só redesenha uma vez por segundo, e o café uma vez por minuto, só enquanto visíveis.
- É um botão só para o VoiceOver, que diz o que está acontecendo.

## Volume
```swift
final class VolumeModel: ObservableObject {
    @Published private(set) var level: Double     // 0 a 1
    @Published private(set) var isMuted: Bool
    var onChange: () -> Void                      // mostra o volume no notch
    func read(level: Double, isMuted: Bool)
}
```
- A primeira leitura só guarda o valor. Depois, `onChange` é chamado quando algo mudou e `volumeInNotch` está ligado.
- `start()` escuta, pelo CoreAudio, o volume e o mudo da saída padrão, sem timer. Ao trocar de saída, escute a nova e guarde o valor dela sem mostrar. Saída sem controle de volume fica quieta. Não peça permissão: isto não é o volume por app.
- `VolumeView(model:)` fica dentro da faixa do notch, sem descer: ícone e porcentagem à esquerda, barra à direita, e o ícone cortado no mudo.
