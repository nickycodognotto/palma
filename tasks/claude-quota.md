---
id: claude-quota
title: Cota do Claude de 5 horas e semanal
depends_on: [shared-base]
acceptance:
  - name: cota do Claude
    command: bash scripts/test-app.sh Quota && bash scripts/test.sh AgentLink && bash scripts/check-app.sh
    proves:
      - As duas cotas mostram a porcentagem e quando zeram.
      - Só os números da cota chegam ao Palma, nada sobre a sua sessão.
      - A sua linha de status continua igual, mesmo com o Palma fechado.
      - Desligar devolve a configuração exatamente como era.
      - Depois do horário em que a cota zera, o número antigo some.
protected:
  - Tests/App/Quota/QuotaTests.swift
---
Mostre a cota do Claude na aba Agentes. Leia `CLAUDE.md` e `Tests/App/Quota/QuotaTests.swift`. Use **só** os campos `rate_limits` que o Claude Code entrega à linha de status. Nunca leia login, chaves ou outros arquivos dele, nem acesse a internet.

Mude só:
- `Packages/AgentLink/Sources/AgentLink/ClaudeQuota.swift` (novo)
- `Packages/AgentLink/Sources/AgentLink/ClaudeSettings+StatusLine.swift` (novo). Use as funções auxiliares de `ClaudeSettings.swift`, sem mudar esse arquivo.
- `Sources/Palma/Features/Quota/*`

A base já põe `QuotaCard` na aba e `QuotaSettings` nos Ajustes, encaminha `palma statusline` para `StatusLineCommand` e entrega `.quota(payload:)` a `QuotaModel.receive`.

## Leitura
O JSON traz `"rate_limits":{"five_hour":{"used_percentage":62.4,"resets_at":1000000},"seven_day":{...}}`. `resets_at` é em segundos desde 1970. Qualquer parte pode faltar.
```swift
public struct ClaudeQuota: Equatable, Codable, Sendable {
    public struct Window: Equatable, Codable, Sendable {
        public var percent: Double; public var resetsAt: Date?
        public init(percent: Double, resetsAt: Date?)
    }
    public var fiveHour: Window?; public var weekly: Window?
    public init(fiveHour: Window?, weekly: Window?)
    public static func parse(statusLine: Data) -> ClaudeQuota?   // nil sem nenhuma das duas
    public static func resetLabel(_ date: Date, now: Date, calendar: Calendar) -> String
}
```
`resetLabel`: no mesmo dia, `zera às 14:30`; em outro, `zera segunda, 09:00`. Dias em português, sem depender do idioma do Mac.

## Linha de status (`StatusLineCommand.run`, assinatura já criada pela base)
`palma statusline [--then <base64>]`:
1. Se houver cota no JSON, envia `.quota(payload:)` com o `ClaudeQuota` em `JSONEncoder`, e mais nada. Erros de envio são ignorados.
2. Com `--then`, roda o comando original com `/bin/sh -c`, na mesma pasta e ambiente, entrega a mesma entrada, repassa a saída e devolve o mesmo código. Escreva a entrada sem travar se o comando não a ler ou se ela for grande (sem SIGPIPE).
3. Sem `--then`, não escreve nada e devolve 0.

O Claude Code chama isso muitas vezes e pode interromper no meio: seja rápido e não deixe o comando original rodando sozinho.

## Configurações
```swift
extension ClaudeSettings {
    public static func installStatusLine(in data: Data?, command: String) throws -> Data
    public static func removeStatusLine(from data: Data, command: String) throws -> Data
}
```
- Já existe uma linha: troque só `command` por `<command> --then <base64 do original>` e mantenha os outros campos, como `padding`. Não existe: `{"type":"command","command":"<command>"}`.
- Remover desfaz exatamente isso. Se a pessoa trocou a linha depois, não mexa nela.
- Instalar duas vezes não muda nada. Se a linha atual já é do Palma com outro caminho (o app mudou de lugar), troque o caminho em vez de embrulhar de novo.
- Uma `statusLine` em formato desconhecido lança `InvalidSettings`.

## Modelo
```swift
init(context: FeatureContext, command: String = "\(AgentsModel.quotedHelper) statusline")
var fiveHour: ClaudeQuota.Window? { get }   // nil sem leitura ou depois de resetsAt
var weekly: ClaudeQuota.Window? { get }
@Published private(set) var isConnected: Bool
func receive(_ payload: Data)
func connect() throws
func disconnect() throws
```
A última leitura fica em `context.store` (`quota.last`). Uma leitura sem uma das cotas mantém a anterior. Conteúdo ilegível é ignorado. Use `context.now()`. Arquivo: `context.home/.claude/settings.json`, sempre por `EditableFile`.

## Telas
- `QuotaCard`: como em `agents()` de `docs/prototipo/index.html`: "5 horas" e "Semanal", cada uma com o horário, a porcentagem arredondada e a barra na cor `#e8896a`. Cota sem dado: "Ainda sem leitura" e barra vazia. Se `isConnected` for falso e não houver leitura: "Ligue a cota em Ajustes, Conexões.". Com a aba aberta, some na hora em que zera, sem timer rodando com o notch fechado. VoiceOver lê nome, valor e horário.
- `QuotaSettings`: seção "Cota do Claude" com ligar e desligar. Explique que usa a linha de status, mantém a que já existe, guarda uma cópia do arquivo e que a leitura chega no próximo uso do Claude Code. Siga `AgentsSettings.swift`, inclusive fora do `Palma.app` e em erro.
