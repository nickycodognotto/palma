---
id: shared-base
title: Base comum das novas funções
depends_on: []
acceptance:
  - name: base comum
    command: bash scripts/test-app.sh Shared
    proves:
      - A biblioteca do Terminal (SwiftTerm) faz parte do app.
      - Mudar um arquivo seu mantém atalhos e permissões e guarda uma cópia do original.
      - Um arquivo que mudou no meio do caminho nunca é sobrescrito.
      - Uma pergunta feita ao Palma recebe resposta, e uma sem resposta não trava os outros avisos.
      - Com o Palma fechado, a pergunta desiste na hora.
      - Criar as funções novas não escreve nada na sua pasta de usuário.
  - name: o que já existia continua funcionando
    command: bash scripts/test-app.sh Shared && bash scripts/test-app.sh Agents && bash scripts/test-app.sh Base && bash scripts/test.sh LocalLink && bash scripts/check-app.sh
    proves:
      - A aba Agentes, os avisos e o comando palma funcionam como antes.
      - O app compila, e o notch mantém os tamanhos.
protected:
  - Tests/App/Shared/SharedTests.swift
---
Prepare tudo o que as outras dez tarefas compartilham, para que cada uma mexa só nos próprios arquivos. Elas rodam ao mesmo tempo, depois desta. Não faça a função de nenhuma: deixe modelos e telas mínimos, que compilam.

Leia `CLAUDE.md` e o teste `Tests/App/Shared/SharedTests.swift`. Não mude `scripts/**`, `Packages/*/Package.swift`, docs nem testes. Não crie pacotes novos. Não baixe nada.

## SwiftTerm
O código está em `Vendor/SwiftTerm`, colocado pela pessoa. Se a pasta não existir, pare e avise: não baixe nem escreva um substituto.
O `Package.swift` da SwiftTerm pede pacotes da internet, então **não** a use como pacote. No `Package.swift` da raiz, crie `.target(name: "SwiftTerm", path: "Vendor/SwiftTerm/Sources/SwiftTerm")` e ponha-a como dependência do app e dos testes (por exemplo, `.target(name: "SwiftTerm")` em `modules`). Confira que os ajustes do fim do arquivo (nomes de pasta "notes", "notices" e "clock") seguem funcionando. Não mude o código dela. Mantenha o arquivo `LICENSE`.

## Contexto (`Features/FeatureContext.swift`)
- `init(folder:store:uptime:home:)`: `home: URL` é o último, com a pasta do usuário como padrão. `let home: URL`.
- `var ringClock: () -> Void = {}` e `var silenceClock: () -> Void = {}`. Ficam mudos nos testes; `Features.start()` liga os dois a `ClockSound.ring()` e `ClockSound.silence()`.

## Arquivos da pessoa (`Features/EditableFile.swift`)
Tire de `AgentsModel` a leitura e a gravação seguras e faça ele usar isto:
```swift
struct EditableFile {
    let url: URL
    func read() throws -> Data?   // nil só quando o arquivo não existe
    func write(_ data: Data, replacing original: Data?) throws
}
```
`write` mantém o que `AgentsModel.save` já faz: segue links simbólicos, cria a pasta, guarda uma vez a cópia `<nome>.palma-backup` ao lado do arquivo real, mantém as permissões e troca o arquivo de uma vez. A novidade: se o conteúdo atual não for igual a `original` (inclusive existir quando era `nil`), lança erro e não muda nada.

## Comandos (`Packages/LocalLink`)
Novos casos de `Command`:
- `.permission(agent: String, payload: Data)`: `palma permission claude`, só `claude`; o conteúdo vem da entrada padrão.
- `.commandFinished(text: String, seconds: Double, status: Int)`: `palma command-finished --seconds 134 --status 1`, as duas opções obrigatórias; `parse` devolve `text: ""`, e o texto vem da entrada padrão.
- `.quota(payload: Data)`: não tem forma em `parse`; quem envia é `palma statusline`.

Pergunta com resposta, só para `.permission`:
```swift
public final class Reply: @unchecked Sendable {
    public func send(_ data: Data)            // a primeira chamada escreve e fecha; as outras não fazem nada
    public func whenCancelled(_ action: @escaping @Sendable () -> Void)
}
// Server
public init(path: String, onCommand: @escaping @Sendable (Command) -> Void,
            onRequest: @escaping @Sendable (Command, Reply) -> Void = { _, _ in }) throws
// Client
public static func request(_ command: Command, to path: String, timeout: TimeInterval) throws -> Data?
```
- Hoje a mensagem acaba quando o cliente fecha. Em `request`, ela acaba em um byte `\n` (o JSON do `JSONEncoder` nunca tem um), e a conexão segue aberta. O servidor aceita os dois fins.
- A espera pela resposta não ocupa a thread do servidor. Use uma fonte de leitura do Dispatch para notar o cliente que saiu.
- `whenCancelled` roda uma vez se o cliente sair antes da resposta, e na hora se já saiu. Depois de `send`, nunca. Um `Reply` solto sem resposta fecha a conexão. Nenhum descritor vaza, nem com `stop()`.
- `request` devolve `nil` quando o tempo acaba ou a conexão fecha sem resposta. Lança erro logo se o app está fechado. Escrever para quem saiu nunca derruba o processo (SIGPIPE).

## Linha de comando (`CommandLineClient.swift`, `main.swift`)
Mantenha a chamada atual e acrescente ao fim, com padrões inofensivos: `request: (Command, TimeInterval) throws -> Data? = { _, _ in nil }` e `output: (Data) -> Void = { _ in }`. Em `main.swift`, ligue a `Client.request` e à saída padrão.
- `permission`: pergunta com limite de 60 segundos e escreve só a resposta, se houver. Sempre termina com 0, mesmo com o app fechado, e então não escreve nada: é assim que o Claude Code pergunta no terminal. Argumentos errados: 64.
- `command-finished`: lê o texto da entrada, envia e termina com 0 mesmo se falhar.
- `statusline`: chama `StatusLineCommand.run(argumentos seguintes, input: input(), send: send, output: output)`.

## Agentes (`AgentsModel.swift`)
- `func update(_ event: AgentEvent)`: muda as sessões sem criar aviso.
- `var onCommand: (Command) -> Void = { _ in }`: recebe, por `receive`, os comandos que não são de agentes (`.commandFinished` e `.quota`).
- `var onRequest: (Command, Reply) -> Void = { _, _ in }`: chamado na thread principal com o que vem de `Server.onRequest`.
- `var isAskingPermission: (String) -> Bool = { _ in false }`: quando for `true` para a sessão de um evento `.waiting` do Claude, `receive` ignora o evento inteiro. O pedido já está na tela.
- `static var quotedHelper: String`: o caminho do comando já entre aspas para o shell, como `defaultHookCommand` faz hoje. O padrão dele passa a usá-lo.

Em `Packages/AgentLink/Sources/AgentLink/ClaudeSettings.swift`, só troque `private` por acesso interno nas funções auxiliares (`parse`, `serialize`, `hooks`, `groups`, `contains`, `isCommand`, `removing`): duas tarefas vão usá-las em arquivos próprios, sem tocar nesse.

Outra tarefa vai acrescentar um caso a `Command`. Fora de `AgentsModel.receive`, todo `switch` sobre ele precisa de `default`.

## Avisos, bandeja e preferências
- `Feature.clockSound` em Preferences, ligado como os outros.
- `NoticeSource.longCommand` (valor "longCommand"): interruptor `.noticeLongCommand`, nome "Terminal", símbolo "terminal", cor `0x5fd38d`.
- `NoticeCenter.contains(id: String) -> Bool`: na tela ou na fila.
- `TrayModel.keep(_ urls: [URL])`: guarda os arquivos que existem, sem aviso. `drop` passa a usá-lo.

## Modelos e telas mínimos
Crie cada um em seu arquivo, com estes nomes. As outras tarefas trocam o conteúdo, mas `Features` já os cria e chama:

| Propriedade de `Features` | Arquivo em `Sources/Palma/Features/` | Criação |
|---|---|---|
| `permissions` | `Permissions/PermissionsModel.swift` | `PermissionsModel(context:agents:)` |
| `quota` | `Quota/QuotaModel.swift` | `QuotaModel(context:)` |
| `longCommands` | `LongCommand/LongCommandModel.swift` | `LongCommandModel(context:)` |
| `terminal` | `Terminal/TerminalModel.swift` | `TerminalModel(context:)` |
| `sound` | `Sound/SoundModel.swift` | `SoundModel(context:)` |
| `screenshots` | `Screenshots/ScreenshotsModel.swift` | `ScreenshotsModel(context:tray:)` |
| `reviews` | `Reviews/ReviewsModel.swift` | `ReviewsModel(context:dev:)` |

Todos são `@MainActor final class ...: ObservableObject`. Ligações em `Features`:
- `agents.onCommand`: `.commandFinished` vai para `longCommands.receive(text:seconds:status:)`, e `.quota` vai para `quota.receive(_ payload: Data)`.
- `agents.onRequest`: para `.permission`, chama `permissions.receive(payload) { data in ... }`, que devolve `String?` (`@discardableResult func receive(_ payload: Data, answer: @escaping (Data?) -> Void) -> String?`). Com `Data`, chame `reply.send(data)`; com `nil`, `reply.send(Data())`. Se veio um id, `reply.whenCancelled` chama `permissions.cancel(id)` na thread principal. No modelo mínimo, `receive` chama `answer(nil)` e devolve `nil`.
- `agents.isAskingPermission` usa `permissions.isAsking(session: String) -> Bool`.
- `start()` chama `start()` de `terminal`, `sound`, `screenshots` e `reviews`.
- `preferencesChanged()` chama `permissions.preferencesChanged()` e `screenshots.preferencesChanged()`.
- `AgentsModel` passa a usar `context.home` + `.claude/settings.json`. Criar modelos só lê: nada é escrito, nenhum programa roda.

Crie também:
- `Features/Clock/ClockSound.swift`: `@MainActor enum ClockSound { static func ring(); static func silence() }`, vazios.
- `Features/Quota/StatusLineCommand.swift`: `enum StatusLineCommand { static func run(_ arguments: [String], input: Data, send: (Command) throws -> Void, output: (Data) -> Void) -> Int32 }`, que devolve 0.
- `Features/Quota/QuotaCard.swift`: `struct QuotaCard: View { init(model: QuotaModel) }`, com o texto "Ainda sem leitura" no fundo `Palette.card`.
- Telas de Ajustes, cada uma com `init(model:)` e, por enquanto, corpo vazio: `Permissions/PermissionSettings.swift`, `Quota/QuotaSettings.swift`, `LongCommand/LongCommandSettings.swift`, `Terminal/TerminalSettings.swift` e `Sound/SoundSettings.swift`.

## Telas compartilhadas
- `AgentsTab`: dois cartões com `SplitRow` (1,3 e 1), as sessões à esquerda e `QuotaCard` à direita, como no protótipo (`docs/prototipo/index.html`).
- `SettingsView`, aba "Conexões", nesta ordem: Agentes, `PermissionSettings`, `QuotaSettings`, `LongCommandSettings`, `TerminalSettings`, `SoundSettings`, Notas e Dev. Em "Geral", acrescente "Som no timer e no alarme" (`.clockSound`). Troque "Fones, Wi-Fi, disco e Foco" por "Fones, Wi-Fi e disco".
- `NotchController.updateEscape`: a tecla Esc fecha o notch só quando ele está aberto **e** `features.terminal.isFocused` é falso, porque programas do Terminal usam Esc. `TerminalModel` tem `@Published var isFocused = false` e `var onFocusChange: () -> Void = {}`; ligue este a `updateEscape`.
