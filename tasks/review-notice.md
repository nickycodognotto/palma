---
id: review-notice
title: Aviso de PR esperando sua revisão
depends_on: [shared-base]
acceptance:
  - name: pedidos de revisão
    command: bash scripts/test-app.sh Reviews && bash scripts/test-app.sh Dev && bash scripts/check-app.sh
    proves:
      - Um novo pedido de revisão mostra um aviso com o projeto e o número do PR.
      - Vários pedidos novos viram um aviso só.
      - A primeira leitura é silenciosa, e reabrir o app não repete avisos.
      - Uma falha do gh não apaga a lista nem gera avisos falsos.
      - O restante da aba Dev continua como antes.
protected:
  - Tests/App/Reviews/ReviewsTests.swift
---
Avise quando alguém pedir a revisão da pessoa em um PR do GitHub. Leia `CLAUDE.md` e `Tests/App/Reviews/ReviewsTests.swift`. Os testes nunca chamam o `gh` de verdade.

Mude só `Packages/DevKit/Sources/DevKit/ReviewRequest.swift` (novo), `Sources/Palma/Features/Reviews/*` e `Sources/Palma/Tabs/DevTab.swift`. A base já cria o modelo e chama `start()`.

```swift
// DevKit
public struct ReviewRequest: Equatable, Sendable {
    public var number: Int, title: String, url: String, project: String   // project: repository.name
    public init(number: Int, title: String, url: String, project: String)
    public static func parse(gh: Data) throws -> [ReviewRequest]
}
// ReviewsModel
init(context: FeatureContext, dev: DevModel, run: @escaping DevModel.Runner = DevModel.runProgram)
@Published private(set) var requests: [ReviewRequest]
func start()
func refresh() async
func open(_ request: ReviewRequest)
```
- **Leitura:** `gh search prs --review-requested=@me --state=open --archived=false --limit 50 --json number,title,url,repository`, com pasta `nil`. Cobre todos os repositórios da pessoa, não só as pastas escolhidas.
- **Novidade:** um endereço que não estava na leitura anterior. Os endereços conhecidos ficam em `context.store` (`reviews.known`), para avisar também do que chegou com o Palma fechado. A primeira leitura de todas é silenciosa. Um pedido que saiu da lista e voltou avisa de novo. Resposta `nil` ou ilegível não muda nada. Uma leitura lenta nunca substitui uma mais nova.
- **Aviso:** origem `github`, botão "Ver". Um: "Pediram sua revisão", com detalhe `vitrine, PR 42`. Vários: "Pediram sua revisão em 3 PRs", com os detalhes separados por `; `. O botão põe `dev.section = .github` e chama `context.openTab(.dev)`.
- **Quando ler:** ao abrir o app e a cada 5 minutos, só enquanto a aba Dev estiver visível nas preferências e `.noticeGitHub` ligado. Siga `updateWatch()` de `DevModel.swift`, mas sem exigir pastas. Sem isso, nenhum timer.
- **Aba Dev, GitHub:** no topo da lista, os pedidos com ponto e texto "Pede sua revisão" na cor `#c9b8ff`, como no protótipo (`docs/prototipo/index.html`). Um PR que também está na lista dos projetos aparece uma vez só, neste estado. Clicar abre no navegador, só endereços `https`. Ao abrir a seção, atualize também os pedidos. Mostre os pedidos mesmo sem pastas escolhidas; sem pedidos, mantenha as mensagens atuais.
