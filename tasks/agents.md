---
id: agents
title: "Aba Agentes e comando palma"
depends_on: [base]
acceptance:
  - name: "testes dos agentes"
    command: bash scripts/test-app.sh Agents
    proves:
      - "A aba mostra quem trabalha, quem espera e quem terminou, com o aviso certo para cada caso."
      - "O aviso de espera some sozinho quando o agente volta a trabalhar."
      - "Conectar e desconectar o Claude Code preserva as configurações da pessoa, e um arquivo estragado não é tocado."
      - "O comando palma envia avisos e nunca atrapalha o agente quando o app está fechado."
protected:
  - Tests/App/Agents/**
  - scripts/test-app.sh
timeout_minutes: 60
verify_timeout_minutes: 20
---
Ligue Claude Code, Codex, Octtum e outros programas ao notch. Leia `CLAUDE.md`, `docs/MODELO.md` e, em `docs/prototipo/index.html`, `V.agents`, `.ag` e `EV`. Os pacotes `AgentLink` e `LocalLink` já fazem a leitura e a comunicação.

Mude só `Sources/Palma/Features/Agents/`, `Sources/Palma/Tabs/AgentsTab.swift` e `Sources/Palma/main.swift`.

## Modelo
```swift
final class AgentsModel: ObservableObject {
    static var defaultClaudeSettings: URL      // ~/.claude/settings.json
    static var defaultHookCommand: String      // "<Palma.app>/Contents/Helpers/palma" hook claude
    init(context: FeatureContext, claudeSettings: URL = AgentsModel.defaultClaudeSettings,
         hookCommand: String = AgentsModel.defaultHookCommand)
    @Published private(set) var sessions: [AgentEvent]     // ordem de AgentBoard
    var isWorking: Bool { get }
    var onWorkingChange: (Bool) -> Void                    // só quando muda
    func receive(_ command: Command)                       // de LocalLink
    @Published private(set) var isClaudeConnected: Bool
    func connectClaude() throws; func disconnectClaude() throws
}
```
- `start()` abre `Server` em `context.folder/palma.sock` e passa cada comando para a thread principal. Crie a pasta antes. Encerre ao sair.
- `.hook` usa `AgentParser`; o que não é entendido é ignorado.

| O que chega | Aviso (`source` é `claude` ou `codex`) |
|---|---|
| trabalhando | nenhum; tira o aviso de espera daquela sessão |
| esperando | `Claude Code precisa de você`, detalhe `vitrine: <mensagem>` ou só `vitrine`, botão `Ok`, com `waitsForAnswer` |
| terminou | tira o de espera; `Claude Code terminou` ou `Codex terminou`, detalhe com o projeto, botão `Abrir`, que chama `context.openTab(.agents)` |
| fechou | tira o de espera; nenhum aviso |

- `.notify` vira um aviso com o título, o detalhe e a origem recebidos. Com origem `octtum`, também entra na aba: sessão `octtum`, projeto igual ao detalhe, estado terminado e mensagem igual ao título.
- Mensagens dos agentes nunca vão para logs nem para o disco.
- Permitir ou negar pelo notch fica para o próximo plano: não ofereça botões que não funcionam.

## Conectar
`connectClaude` e `disconnectClaude` usam `ClaudeSettings` e só rodam por um botão em `AgentsSettings`. Siga atalhos (symlinks), crie a pasta se faltar, guarde uma cópia do original ao lado como `settings.json.palma-backup` se ela ainda não existir, e grave de forma atômica mantendo as permissões. Se o arquivo não puder ser entendido, lance o erro e não mude nada; a tela diz isso em português. `isClaudeConnected` vem do conteúdo do arquivo, lido no `init` e depois de cada mudança.

Para o Codex, `AgentsSettings` mostra a linha para pôr no topo de `~/.codex/config.toml`, com botão de copiar: `notify = ["<caminho do palma>", "hook", "codex"]`. Não altere esse arquivo. Fora do `.app`, avise que é preciso abrir o `Palma.app`.

## Comando
`CommandLineClient.swift`:
```swift
enum CommandLineClient {
    /// nil quando os argumentos não são um comando, e o app abre normalmente.
    static func run(_ arguments: [String], input: () -> Data, send: (Command) throws -> Void) -> Int32?
}
```
`arguments` não inclui o nome do programa. Só `notify` e `hook` são comandos. Argumentos errados devolvem 64 com o uso em português. Um `hook` com conteúdo vazio lê `input()`. Se o envio falhar, `hook` devolve 0 em silêncio, para nunca travar o agente, e `notify` devolve 1 com uma mensagem. `main.swift` chama isso antes de tudo, com `Client.send` e o mesmo socket.

## Aba
Cada linha tem marca, nome do agente, projeto, mensagem ou estado (`Trabalhando`, `Esperando você`, `Terminou`) e um indicador: girando, chamando atenção ou certo. Sem sessões, diga `Conecte o Claude Code em Ajustes, Conexões.`; se ele já está conectado, `Nenhum agente trabalhando agora.` Use `ScrollView` só quando houver mais de 3 sessões: os testes desenham a aba com `ImageRenderer`, que não desenha o que está dentro dele. Não mostre a cota do Claude: as sessões ocupam a largura toda.
