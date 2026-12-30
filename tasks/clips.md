---
id: clips
title: "Área de transferência na Bandeja"
depends_on: [base]
acceptance:
  - name: "testes da área de transferência"
    command: bash scripts/test-app.sh Clips
    proves:
      - "O que a pessoa copia entra na lista; senhas marcadas como sigilosas não entram."
      - "Buscar, fixar, copiar de novo e limpar funcionam, e os fixados ficam no topo."
      - "Só os itens fixados continuam depois de reabrir o app; o resto nunca é gravado no disco."
      - "Os fixados ficam em um arquivo que só a própria pessoa pode ler, e desafixar tira o item dele."
protected:
  - Tests/App/Clips/**
  - scripts/test-app.sh
timeout_minutes: 45
verify_timeout_minutes: 20
---
Mostre os últimos 20 itens copiados. Leia `CLAUDE.md`, `docs/MODELO.md` e, em `docs/prototipo/index.html`, `V.tray`, `clipRows`, `#cl2` e `.clipi`. As regras de limite, repetição e sigilo já estão no pacote `Clipboard`.

Mude só `Sources/Palma/Features/Clips/`. `TrayTab` já mostra `ClipsCard` ao lado dos arquivos, que são de outra tarefa.

```swift
final class ClipsModel: ObservableObject {
    init(context: FeatureContext, pasteboard: NSPasteboard = .general)
    @Published private(set) var history: ClipHistory
    @Published var query: String
    var visible: [ClipItem] { get }        // busca aplicada, fixados primeiro, mantendo a ordem em cada grupo
    func checkPasteboard()                 // guarda o conteúdo se o changeCount mudou
    @discardableResult func setPinned(_ pinned: Bool, _ item: ClipItem) -> Bool
    func copy(_ item: ClipItem)
    func remove(_ item: ClipItem)
    func clear()                           // mantém os fixados
}
```
- O que já estava copiado quando o app abriu não entra. Leia os tipos antes do conteúdo: se `ClipHistory` recusaria, nem leia. Texto tem preferência; senão, imagem PNG ou TIFF, guardada como PNG, de até 10 MB. Arquivos copiados no Finder não entram.
- `copy` põe o item de volta na área de transferência e no topo da lista, sem duplicar.
- Só os fixados são gravados, em `context.folder/clips.json`: codifique uma cópia de `ClipHistory` depois de `clear()`. Os outros itens vivem só na memória e somem ao fechar o app; o conteúdo deles nunca vai para o disco, nem em arquivo temporário. Grave antes de `setPinned`, `remove` ou `copy` terminarem, apenas quando os fixados mudaram, de forma atômica e com permissão 0600 desde a criação. Desafixar ou remover tira o item do arquivo na hora. Se o arquivo estiver estragado, comece vazio. O conteúdo nunca vai para logs.
- O macOS não avisa quando algo é copiado. Em `start()`, compare o `changeCount` uma vez por segundo, com tolerância de 0,5 s. Pare com a tela bloqueada ou apagada, e com a aba Bandeja escondida nos Ajustes. Só o contador é lido quando nada mudou.
- O macOS novo pode pedir permissão para ler o que outros apps copiam. Confira `NSPasteboard.accessBehavior` quando existir (`#available`): se foi negado, não insista e mostre `Permita a colagem em Ajustes do Sistema, Privacidade e Segurança.`

`ClipsCard(model:)`: campo de busca, contagem `12 de 20`, `Limpar` e a lista em duas colunas com rolagem. O clique copia e mostra `Copiado` por um instante. Cada item tem um botão de fixar; no limite de 10, ele não faz nada além de avisar com o texto de ajuda. Imagens aparecem em miniatura com o tamanho. Enquanto há busca digitada, chame `setNotchTyping(true)`; ao sumir da tela, limpe a busca e chame com `false`. Botões com nome para o VoiceOver.
