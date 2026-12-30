---
id: claude-permission
title: Permitir ou negar pedidos do Claude Code
depends_on: [shared-base]
acceptance:
  - name: pedidos do Claude
    command: bash scripts/test-app.sh Permission && bash scripts/test-app.sh Agents && bash scripts/test.sh AgentLink && bash scripts/check-app.sh
    proves:
      - O comando aparece inteiro, com as opções extras e com caracteres escondidos à mostra.
      - Nada é permitido sem você apertar Permitir, e cada pedido é respondido uma vez só.
      - Sem resposta, ou com os avisos do Claude desligados, a pergunta fica no terminal.
      - A mesma pergunta não aparece em dois avisos.
      - Ligar e desligar mantém o resto das configurações do Claude Code.
protected:
  - Tests/App/Permission/PermissionTests.swift
---
Deixe a pessoa permitir ou negar pelo notch o que o Claude Code pede. Leia `CLAUDE.md` e `Tests/App/Permission/PermissionTests.swift`. É a parte mais sensível do app: na dúvida, a pergunta vai para o terminal.

Mude só:
- `Packages/AgentLink/Sources/AgentLink/PermissionRequest.swift` (novo)
- `Packages/AgentLink/Sources/AgentLink/ClaudeSettings+Permission.swift` (novo). Use as funções auxiliares de `ClaudeSettings.swift`, sem mudar esse arquivo.
- `Sources/Palma/Features/Permissions/*`
- `Sources/Palma/Tabs/AgentsTab.swift` (só o cartão das sessões; o da cota é de outra tarefa)

## Como funciona
O gancho oficial `PermissionRequest` roda `palma permission claude` e entrega um JSON com `session_id`, `cwd`, `tool_name` e `tool_input`. A base já leva isso até `PermissionsModel.receive` e devolve a resposta. O comando desiste em 60 segundos; se ele sair antes (tempo esgotado ou resposta no terminal), a base chama `cancel(id)`. Sem nada escrito, o Claude Code pergunta no terminal.

```swift
// AgentLink
public struct PermissionRequest: Equatable, Sendable {
    public var session: String, project: String, tool: String, text: String
    public static func parse(_ data: Data) -> PermissionRequest?
    public static func reply(allow: Bool) -> Data
}
extension ClaudeSettings {
    public static func installPermission(in data: Data?, command: String) throws -> Data
    public static func removePermission(from data: Data, command: String) throws -> Data
}
// PermissionsModel
struct Pending: Identifiable, Equatable { let id: String; let request: PermissionRequest }
init(context: FeatureContext, agents: AgentsModel, hookCommand: String = "\(AgentsModel.quotedHelper) permission claude")
@Published private(set) var requests: [Pending]
@Published private(set) var isConnected: Bool
@discardableResult func receive(_ payload: Data, answer: @escaping (Data?) -> Void) -> String?
func answer(_ id: String, allow: Bool)
func cancel(_ id: String)                 // não chama answer
func isAsking(session: String) -> Bool
func preferencesChanged()
func connect() throws
func disconnect() throws
```

## Texto do pedido
- Primeiro o valor principal: `command`, `file_path` ou `url`, o primeiro que existir. Depois, uma linha `nome: valor` para cada outro campo, em ordem alfabética. Só `description` fica de fora, porque é a explicação do Claude, não o que vai rodar. Textos vão crus; outros valores, em JSON.
- Nunca corte. Quebras de linha e tabs ficam; outros caracteres de controle ou de formatação invisível (categorias Cc e Cf) viram `\u{202e}`, em hexadecimal minúsculo.
- `AskUserQuestion` e `ExitPlanMode` precisam do terminal: `parse` devolve `nil`.

## Resposta
`{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{"behavior":"allow"}}}`, ou `"behavior":"deny"` com `"message":"Negado no Palma"`. Nunca mande `updatedInput` nem `updatedPermissions`. Confira o formato na documentação do Claude Code, se tiver acesso.

## Modelo
- Aviso da origem `claude`, `waitsForAnswer`, botões "Permitir" e "Negar", texto inteiro no detalhe. Título "Claude quer rodar em vitrine" para `Bash` e "Claude quer usar Edit em vitrine" para os outros. Se `NoticeLayout.scrolls` for verdadeiro, acrescente " (role para ver tudo)".
- Ao receber, `agents.update` põe a sessão em `.waiting` com o texto. Ao responder, `.working`.
- Pedido ilegível ou `.noticeClaude` desligado: chame `answer(nil)` e devolva `nil`. Se os avisos forem desligados com pedidos abertos, `preferencesChanged()` faz `answer(nil)` para todos.
- Cada `answer` roda no máximo uma vez. Responder ou cancelar tira o aviso certo, na tela ou na fila. Vários pedidos ao mesmo tempo, até da mesma sessão, não se misturam.
- O texto nunca vai para o disco nem para logs.

## Telas
- `AgentsTab`: a sessão com pedido mostra o texto inteiro, quebrando linha (o cartão rola), e os botões "Permitir", na cor do Claude, e "Negar", como em `agents()` de `docs/prototipo/index.html`. Mostre todos os pedidos da sessão. Nomes para o VoiceOver.
- `PermissionSettings`: seção "Pedidos do Claude Code" com ligar e desligar. Explique que muda `~/.claude/settings.json`, guarda uma cópia, e que sem resposta em 60 segundos a pergunta aparece no terminal. Siga `AgentsSettings.swift`, inclusive fora do `Palma.app` e em erro.

## Configurações
`context.home/.claude/settings.json`, sempre por `EditableFile`. Em `hooks.PermissionRequest`, acrescente `{"hooks":[{"type":"command","command":"...","timeout":70}]}`, sem repetir nem mexer no resto. `isConnected`: instalar de novo não mudaria nada. JSON inválido lança erro e fica como está.
