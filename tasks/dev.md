---
id: dev
title: "Aba Dev"
depends_on: [base]
acceptance:
  - name: "testes da aba Dev"
    command: bash scripts/test-app.sh Dev
    proves:
      - "Mostra as portas abertas, os projetos escolhidos e os PRs deles."
      - "Avisa quando os testes de um PR quebram ou ele fica pronto, sem avisar na primeira leitura."
      - "Converte JSON, Base64, UUID, data e cor, com uma explicação quando o texto não serve."
protected:
  - Tests/App/Dev/**
  - scripts/test-app.sh
timeout_minutes: 75
verify_timeout_minutes: 20
---
Faça as quatro partes da aba Dev: Portas, GitHub, Projetos e Converter. Leia `CLAUDE.md`, `docs/MODELO.md` e, em `docs/prototipo/index.html`, `V.dev`, `DEV` e `TOOL`. O pacote `DevKit` já entende a saída dos programas e converte.

Mude só `Sources/Palma/Features/Dev/` e `Sources/Palma/Tabs/DevTab.swift`.

```swift
enum DevSection: String, CaseIterable { case ports, github, projects, converter }
enum DevTool: CaseIterable { case json, base64, uuid, date, color }

final class DevModel: ObservableObject {
    /// Programa ("lsof", "git" ou "gh"), argumentos e pasta. Devolve o que ele escreveu, ou nil se não pôde rodar.
    typealias Runner = @Sendable (String, [String], URL?) async -> Data?
    struct Project: Equatable { let folder: URL; let status: ProjectStatus }
    struct Request: Equatable { let project: String; let pullRequest: PullRequest }

    init(context: FeatureContext, run: @escaping Runner = DevModel.runProgram)
    @Published var section: DevSection                      // salva
    @Published private(set) var folders: [URL]              // salvas; escolhidas pela pessoa
    @Published private(set) var ports: [OpenPort]
    @Published private(set) var projects: [Project]         // na ordem de folders
    @Published private(set) var requests: [Request]
    @Published var input: String; @Published private(set) var output: String
    func setFolders(_ folders: [URL])
    func refreshPorts() async; func refreshProjects() async; func refreshRequests() async
    func convert(_ tool: DevTool)
}
```
- `runProgram`: caminho completo do programa, sem shell, procurando `gh` em `/opt/homebrew/bin`, `/usr/local/bin` e `/usr/bin`; limite de 15 segundos; leia a saída enquanto roda, fora da thread principal. Código de saída diferente de zero ainda devolve o que saiu. Use `GIT_OPTIONAL_LOCKS=0` e `GH_PROMPT_DISABLED=1`. Nunca leia nem guarde o acesso do `gh`: apenas rode o comando.
- Portas: `lsof -nP -iTCP -sTCP:LISTEN -FpcnT`. `Abrir` vai para `http://localhost:<porta>`. `Encerrar` envia SIGTERM só depois de conferir, com uma leitura nova, que aquele processo ainda usa a porta; se não der, diga por quê.
- Projetos: `git status --porcelain=v2 --branch` em cada pasta. Pasta sem resposta sai da lista. Mostra ramo e `3 mudanças`, `1 mudança` ou `tudo salvo`, e abre no VS Code pelo identificador `com.microsoft.VSCode`; sem ele, no Finder.
- GitHub: em cada pasta, `gh pr list --json number,title,url,isDraft,reviewDecision,statusCheckRollup`. O nome do projeto é o da pasta. Uma falha mantém os PRs já conhecidos daquele projeto. Estados: `Testes quebraram`, `Pronto para mesclar`, `Testes rodando`, `Esperando revisão` e `Rascunho`. O clique abre o PR. Sem `gh`, explique como instalar.
- Novidades, com `PullRequest.news` por projeto, usam `source` `"github"`: título `Testes quebraram` ou `Pronto para mesclar`, detalhe `vitrine, PR 42`, botão `Ver`, que muda `section` para `.github` e chama `context.openTab(.dev)`. A primeira leitura de um projeto não avisa.
- Atualize a parte aberta ao aparecer, e as portas a cada 5 segundos enquanto visíveis. Os PRs também são lidos em segundo plano a cada 5 minutos, com tolerância, apenas se há pastas, a aba Dev está visível nos Ajustes e o aviso do GitHub está ligado.
- `convert` usa `Converter`, com o fuso do Mac. Erros vão para `output`: `Isso não é um JSON válido.`, `Escreva uma cor como #ff9a76.` e `Escreva uma data ou um número de segundos.` UUID ignora o texto. `Copiar` põe o resultado na área de transferência.

`DevTab` segue o protótipo; listas longas rolam. Chame `setNotchTyping(true)` enquanto há texto no campo do conversor e com `false` quando fica vazio ou some; `input` começa vazio. `DevSettings(model:)` adiciona e remove as pastas dos projetos com `NSOpenPanel`. Sem pastas, a aba diz `Escolha seus projetos em Ajustes, Conexões.` O que foi digitado e a saída dos programas não vão para logs.
