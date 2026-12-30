---
id: tray
title: "Arquivos na Bandeja"
depends_on: [base]
acceptance:
  - name: "testes dos arquivos"
    command: bash scripts/test-app.sh Tray
    proves:
      - "Arquivos soltos no notch ficam guardados como atalhos, mesmo depois de reabrir o app."
      - "O original nunca é copiado nem apagado."
      - "O arquivo sai da Bandeja só quando é aceito em outro lugar."
protected:
  - Tests/App/Tray/**
  - scripts/test-app.sh
timeout_minutes: 60
verify_timeout_minutes: 20
---
Guarde arquivos arrastados até o notch. Leia `CLAUDE.md`, `docs/MODELO.md` e, em `docs/prototipo/index.html`, `#drop`, `V.tray`, `.files` e "Arrastar arquivos".

Mude só `Sources/Palma/Features/Tray/`. `TrayTab` já põe `FilesCard` ao lado de `ClipsCard`, que é de outra tarefa. O `NotchController` já chama `pointerDragged` e `pointerReleased`, e `onDrag(true/false)` já leva o notch ao modo de soltar.

```swift
final class TrayModel: ObservableObject {
    @Published private(set) var files: [URL]                  // mais novos primeiro, por Shelf
    func drop(_ urls: [URL])                                  // guarda e avisa
    func remove(_ url: URL)
    func draggedOut(_ url: URL, accepted: Bool)               // sai só se aceito
    func refresh()                                            // relê ao abrir a aba
}
```
- Guarde com `Shelf(store: context.folder/shelf.json)`. Nunca copie, mova nem apague o arquivo.
- `drop` publica um aviso de `source` `"tray"`: `proposta.pdf guardado` para um, `2 arquivos guardados` para vários, detalhe `Está na aba Bandeja` ou `Estão na aba Bandeja`. Arquivos que não existem não contam; se nada foi guardado, nenhum aviso. Não troque a aba salva.
- Arrastar para dentro: em `pointerDragged`, veja se o `changeCount` de `NSPasteboard(name: .drag)` mudou desde o último arrasto e se há arquivos nele. Chame `onDrag(true)` uma vez, quando o arrasto chega a menos de 200 pt do topo e a menos de 300 pt do centro da tela, e `onDrag(false)` ao se afastar ou soltar. Ao soltar em cima do notch, espere o arquivo ser recebido antes de sair desse modo. Um arrasto que começou na própria Bandeja não abre a área de soltar.
- `DropView(model:)`: área tracejada com `Solte para guardar`, destacada quando o arquivo está em cima, aceitando URLs de arquivo.
- `FilesCard(model:)`: ícone de cada arquivo (`NSWorkspace`), nome com reticências e rolagem horizontal. Duplo clique abre. O menu de contexto tem `Mostrar no Finder` e `Tirar da Bandeja`. Vazio: `Arraste um arquivo até o notch.`
- Arrastar para fora precisa saber se o destino aceitou: use um `NSViewRepresentable` com `NSDraggingSource` e chame `draggedOut` com base na operação final. A sessão deve continuar mesmo se o notch fechar no meio.
- Prints automáticos ficam para o próximo plano. Nomes de arquivos não vão para logs. O VoiceOver lê o nome e oferece abrir e tirar.
