---
id: base
title: "Base comum das abas"
depends_on: []
acceptance:
  - name: "testes da base"
    command: bash scripts/test-app.sh Base
    proves:
      - "Um aviso aparece, espera a vez, roda o botão escolhido e respeita o que foi desligado nos Ajustes."
      - "Abrir uma aba por um aviso não muda a última aba escolhida pela pessoa."
      - "Todas as abas são desenhadas dentro do app."
protected:
  - Tests/App/**
  - scripts/test-app.sh
timeout_minutes: 60
verify_timeout_minutes: 20
---
Prepare o app para que cada aba seja preenchida por um agente diferente, ao mesmo tempo, sem dois mexerem no mesmo arquivo. Depois desta tarefa, `NotchView`, `NotchController`, `NotchModel`, `AppDelegate`, `SettingsView`, `TabCatalog` e `Package.swift` não devem precisar de mudanças: deixe todas as ligações prontas, com partes provisórias que as outras tarefas vão substituir. Não faça o conteúdo das abas.

Leia antes `CLAUDE.md`, `docs/MODELO.md`, `Tests/App/Base` e `Sources/Palma`.

## Package.swift
Guarde a lista de produtos em uma constante, use-a no alvo `Palma` e acrescente no fim:

```swift
// One test target at a time, chosen by scripts/test-app.sh.
if let name = Context.environment["PALMA_TEST"] {
    package.targets.append(.testTarget(name: "App\(name)Tests", dependencies: ["Palma"] + modules, path: "Tests/App/\(name)"))
}
```
Em `scripts/test-all.sh`, rode também `bash scripts/test-app.sh <Nome>` para cada pasta de `Tests/App`, uma de cada vez, marcando falha como os outros.

## Contexto e modelos
`Sources/Palma/Features/FeatureContext.swift`:

```swift
@MainActor final class FeatureContext {
    static var defaultFolder: URL            // ~/Library/Application Support/Palma
    let folder: URL                          // criada quando alguém grava
    let store: UserDefaults
    let preferences: Preferences
    let notices: NoticeCenter
    var now: () -> Date = { Date() }         // os testes trocam
    var openTab: (NotchTab) -> Void = { _ in }
    init(folder: URL, store: UserDefaults, uptime: @escaping () -> Double = { ProcessInfo.processInfo.systemUptime })
}
```
`Sources/Palma/Features/Features.swift`: `@MainActor final class Features` com `init(context: FeatureContext)`, `let context` e um modelo por função. `func start()` chama o `start()` de cada modelo.

Regra de todos os modelos: são `@MainActor final class … : ObservableObject`, com `init(context: FeatureContext)`. O `init` só lê o que está salvo. Tudo que observa o Mac, abre processos ou agenda tempo começa em `start()`, para os testes e o `--render` não tocarem no Mac.

Crie cada modelo provisório em seu próprio arquivo, já com o que as ligações usam:

| Propriedade | Arquivo em `Features/` | Já precisa ter |
|---|---|---|
| `music: MusicModel` | `Music/MusicModel.swift` | conformar a `LockMusic` (hoje em `LockScreen/LockMusic.swift`), por enquanto sem música |
| `clock: ClockModel` | `Clock/ClockModel.swift` | |
| `agents: AgentsModel` | `Agents/AgentsModel.swift` | `var onWorkingChange: (Bool) -> Void = { _ in }` |
| `tray: TrayModel` | `Tray/TrayModel.swift` | `var onDrag: (Bool) -> Void`, `func pointerDragged(at: NSPoint, on screen: NSRect)`, `func pointerReleased()` |
| `clips: ClipsModel` | `Clips/ClipsModel.swift` | |
| `notes: NotesModel` | `Notes/NotesModel.swift` | |
| `coffee: CoffeeModel` | `Coffee/CoffeeModel.swift` | `func agentsWorkingChanged(_ isWorking: Bool)` |
| `dev: DevModel` | `Dev/DevModel.swift` | |
| `system: SystemModel` | `System/SystemModel.swift` | |
| `power: PowerModel` | `Power/PowerModel.swift` | `func changed(to status: BatteryStatus?)` |
| `volume: VolumeModel` | `Closed/VolumeModel.swift` | `var onChange: () -> Void` |
| `activity: ActivityModel` | `Closed/ActivityModel.swift` | `init(context:music:clock:agents:coffee:)`, `var onChange: (Bool) -> Void`, `func refresh()` |

`Features` liga `agents.onWorkingChange` a `coffee.agentsWorkingChanged`. `activity.refresh()` também é chamado quando os Ajustes mudam.

## Avisos
`Sources/Palma/Features/Notices/NoticeCenter.swift`, completo nesta tarefa, por cima de `NoticeQueue`:

```swift
@MainActor final class NoticeCenter: ObservableObject {
    @Published private(set) var current: Notice?
    var onShown: () -> Void; var onEnded: () -> Void
    init(preferences: Preferences, uptime: @escaping () -> Double)
    func post(_ notice: Notice, onAction: @escaping (Int) -> Void = { _ in })
    func act(_ index: Int)          // primeiro tira o aviso atual, depois roda a ação dele
    func dismiss()
    func dismiss(id: String)        // também vale para um aviso que ainda está na fila: ele nunca aparece
    func setHovering(_ hovering: Bool); func setPaused(_ paused: Bool)
    func tick()
    func preferencesChanged()
}
```
- `onEnded` só é chamado quando não resta aviso. Agende o próximo `tick` só enquanto houver um aviso que sai sozinho; sem aviso, nenhum timer. Um aviso trocado por outro do mesmo grupo passa a usar a ação nova.
- As origens desligadas nos Ajustes entram em `muted`.

`NoticeSource.swift`: `enum NoticeSource: String, CaseIterable` com `claude, codex, octtum, timer, coffee, github, command, battery, system, tray`. O `rawValue` é o `Notice.source`. Tem `init(_ source: String)`, que devolve `.command` para nomes desconhecidos, e `feature: Feature?`, `name`, `symbol` e `color`. `feature`: noticeClaude, noticeCodex, noticeOcttum, noticeTimer, noticeCoffee, noticeGitHub, noticeCommand, noticeBattery, noticeSystem e nil para a Bandeja. Use os nomes e as cores do objeto `A` do protótipo. `SourceMark(source:size:)` desenha o quadradinho colorido com o símbolo. `muted` precisa valer também para uma origem desconhecida: normalize o `source` ao receber o aviso.

`NoticeLayout.swift`: `static func height(of notice: Notice?) -> Double`, por enquanto sempre 44. `NotchLayout.frame` recebe o aviso atual e soma essa altura à do notch fechado; atualize todos os usos, inclusive a área do mouse.

## Telas provisórias, uma por arquivo
`NoticeView(center:)`, `DropView(model: TrayModel)`, `VolumeView(model:)` e `ActivityView(features:)`, nas pastas `Notices`, `Tray` e `Closed`. `NotchView` passa a usá-las nos modos `.notice`, `.drop`, `.volume` e `.activity`, com `sized` e `.notchContent`, mantendo o atual para `.rest`, `.capsLock` e `.open`. A atividade continua sendo um botão que abre o notch.

`TabContent` troca `init()` por `init(features: Features)`, e `NotchTab.content` vira `func content(_ features: Features) -> AnyView`. Cada aba recebe o próprio modelo e o observa.
- `HomeTab` mostra lado a lado `MusicCard(model:)` (`Music/MusicCard.swift`) e `ClockCard(model:)` (`Clock/ClockCard.swift`), na proporção 1,3 para 1.
- `TrayTab` mostra `FilesCard(model: TrayModel)` (`Tray/FilesCard.swift`) e `ClipsCard(model: ClipsModel)` (`Clips/ClipsCard.swift`), na proporção 1 para 1,9.

Nos Ajustes, crie a aba "Conexões" com `AgentsSettings(model:)`, `NotesSettings(model:)` e `DevSettings(model:)`, cada uma no arquivo da sua função, provisórias.

## Ligações
- `NotchController`: avisos geram `noticeShown` e `noticeEnded`; `tray.onDrag`, `activity.onChange` e `volume.onChange` geram os eventos do `NotchMachine`. Ao arrastar e soltar o mouse, chame os dois métodos da Bandeja.
- O mouse sobre um aviso chama `notices.setHovering`. Digitação e arquivo arrastado pausam os avisos.
- `EnvironmentValues.setNotchTyping: (Bool) -> Void` leva a digitação até o `NotchModel` daquela tela. As abas chamam com `true` enquanto há texto em um campo, e `false` quando fica vazio ou some.
- `AppState.show(_ tab: NotchTab) -> Bool` troca `selectedTab` sem gravar em `preferences.lastTab`; devolve `false` e não faz nada se a aba está escondida. `AppState.restoreTab()` volta para a aba salva; é chamado quando nenhum notch está mais aberto. `context.openTab` usa `show` e abre o notch da tela em que está o mouse.
- `BatteryStatus` ganha `var isPlugged = false` e `var minutesToFull: Int? = nil`, depois dos campos atuais, preenchidos pelo `BatteryMonitor`. Cada leitura também vai para `features.power`.
- `AppDelegate` cria `Features`, chama `start()` e passa `features.music` ao `LockController`.
- `Renderer` ganha `static func png(_ view: some View) throws -> Data`, e o `write` o usa. `--render` cria seu próprio contexto em uma pasta temporária e também grava `tab-<rawValue>.png` de cada aba. `rest`, `activity` e `open` continuam com os tamanhos que `scripts/check-app.sh` confere.

Rode `scripts/check-app.sh` e `scripts/check-lock.sh` no fim: os dois precisam continuar passando.
