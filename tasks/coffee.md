---
id: coffee
title: "Aba Café"
depends_on: [base]
acceptance:
  - name: "testes do café"
    command: bash scripts/test-app.sh Coffee
    proves:
      - "Cada opção mantém o Mac acordado pelo tempo certo, e desligar encerra na hora."
      - "Quando o café acaba, aparece o aviso, e o botão dá mais uma hora."
      - "Até os agentes terminarem acaba junto com o trabalho deles."
protected:
  - Tests/App/Coffee/**
  - scripts/test-app.sh
timeout_minutes: 45
verify_timeout_minutes: 20
---
Impeça o Mac de dormir pelo notch. Leia `CLAUDE.md`, `docs/MODELO.md` e, em `docs/prototipo/index.html`, `V.cafe`, `cup`, `cs`, `left` e `EVC`. O pacote `Power` já monta os argumentos do `caffeinate`.

Mude só `Sources/Palma/Features/Coffee/` e `Sources/Palma/Tabs/CoffeeTab.swift`.

```swift
final class CoffeeModel: ObservableObject {
    /// Abre o caffeinate com os argumentos e devolve como encerrá-lo.
    typealias Launcher = ([String]) -> (() -> Void)
    init(context: FeatureContext, launch: @escaping Launcher = CoffeeModel.launchCaffeinate)
    @Published private(set) var choice: Coffee.Choice?       // nil desligado
    @Published private(set) var until: Date?                 // nil sem limite de tempo
    @Published private(set) var displayMaySleep: Bool        // salvo; começa ligado
    func choose(_ choice: Coffee.Choice); func turnOff()
    func setDisplayMaySleep(_ value: Bool)                   // com o café ligado, reabre com o tempo que resta
    func agentsWorkingChanged(_ isWorking: Bool)
    func check()                                             // encerra se já venceu
    var statusText: String { get }
    var remainingLabel: String { get }
}
```
- Use `Coffee.arguments` com o `pid` do Palma: se o app cair, o `caffeinate` acaba junto. Só um processo por vez; trocar de opção encerra o anterior. O café não volta sozinho ao reabrir o app.
- `remainingLabel`: `59 min`, `1h05` a partir de uma hora, arredondando para cima, `∞` sem limite, `agentes` até os agentes terminarem, vazio desligado.
- `statusText`: `O Mac dorme normalmente`, `Acordado sem limite`, `Acordado até os agentes terminarem` ou `Acordado por mais 59 min`.
- Ao vencer, encerra e publica um aviso de `source` `"coffee"`: `O café acabou`, detalhe `O Mac já pode dormir`, botões `+1 hora` e `Ok`. O primeiro escolhe `.h1`. Desligar à mão não avisa.
- Com `.untilAgentsFinish`, acaba e avisa quando `agentsWorkingChanged(false)` chega. Se nenhum agente está trabalhando na hora da escolha, não liga. Na aba, essa opção fica apagada nesse caso, com a explicação `Nenhum agente trabalhando`.
- Em `start()` e a cada mudança, agende um único disparo para `until`, refeito quando o Mac acorda. Não confie só no fim do processo.

`CoffeeTab`: xícara grande com vapor quando ligado, parada com "Reduzir movimento", `statusText`, `Desligar`, os botões `15 min`, `30 min`, `1 h`, `2 h`, `5 h`, `Sem limite` e `Até os agentes terminarem`, e o interruptor `Deixar a tela apagar`. Faça a xícara em `CoffeeCup(size:isOn:)`, porque o notch fechado vai usá-la. O tempo só anda com a aba visível. Botões com nome e estado para o VoiceOver.
