---
id: notes
title: "Notas no Obsidian"
depends_on: [base]
acceptance:
  - name: "testes das notas"
    command: bash scripts/test-app.sh Notes
    proves:
      - "A nota entra no destino escolhido, com a data, e o campo fica livre para a próxima."
      - "Se não der para gravar, o texto digitado continua no campo e aparece um motivo."
      - "O cofre, os destinos e a última escolha continuam depois de reabrir o app."
protected:
  - Tests/App/Notes/**
  - scripts/test-app.sh
timeout_minutes: 45
verify_timeout_minutes: 20
---
Escreva notas rápidas no Obsidian pelo notch. Leia `CLAUDE.md`, `docs/MODELO.md` e, em `docs/prototipo/index.html`, `V.notes`. O pacote `Notes` já grava e lista os arquivos.

Mude só `Sources/Palma/Features/Notes/` e `Sources/Palma/Tabs/NotesTab.swift`.

```swift
final class NotesModel: ObservableObject {
    struct Saved: Equatable { let text: String; let destination: String }
    @Published private(set) var vault: URL?                 // pasta do cofre
    @Published private(set) var destinations: [String]      // caminhos .md relativos ao cofre, até 4
    @Published private(set) var destination: String?        // o escolhido
    @Published var draft: String
    @Published private(set) var message: String?            // motivo da última falha
    @Published private(set) var recent: [Saved]             // desta sessão, mais novas primeiro, no máximo 2
    func setVault(_ url: URL?)                              // trocar de cofre apaga os destinos
    func setDestinations(_ paths: [String])                 // além de 4, ignora o resto
    func choose(_ destination: String)
    @discardableResult func save() -> Bool
}
```
- Cofre, destinos e escolha ficam em `context.store`. O texto das notas nunca é salvo ali nem vai para logs. Se a escolha saiu da lista, use o primeiro destino.
- `save` usa `NoteWriter.append` com `context.now()`. Deu certo: limpa `draft` e `message` e põe em `recent`. Falhou: mantém `draft`. Mensagens: `Escolha o cofre do Obsidian em Ajustes, Conexões.` sem cofre; `Escolha onde salvar em Ajustes, Conexões.` sem destino; `Não deu para gravar em <nome>.` nas outras. Texto em branco devolve `false` sem mensagem.
- Não aceite destino que saia da pasta do cofre, como `../fora.md`.

`NotesTab`: campo `Anotar no Obsidian e apertar Enter`, `Salvar em` com um botão por destino, sem `.md` nem pasta no nome, a mensagem de falha e as notas recentes com o destino. Depois de salvar, o cursor continua no campo. Chame `setNotchTyping(true)` enquanto há texto no campo e com `false` quando ele fica vazio ou a aba some. O rascunho fica no modelo ao trocar de aba.

`NotesSettings(model:)`: `Escolher cofre…` com `NSOpenPanel` para pastas, o caminho atual e os destinos escolhidos entre os arquivos de `NoteWriter.notes`, com busca e limite de 4. Liste fora da thread principal: um cofre pode ter milhares de notas.
