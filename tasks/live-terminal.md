---
id: live-terminal
title: Terminal com sessão viva e favoritos
depends_on: [shared-base]
acceptance:
  - name: terminal
    command: bash scripts/test-app.sh Terminal && bash scripts/check-app.sh
    proves:
      - A mesma sessão continua viva ao fechar e abrir o notch.
      - Um programa de verdade roda, mostra o resultado e recebe o que é digitado.
      - Um botão favorito roda o comando na sessão aberta.
      - Os favoritos podem ser adicionados e removidos, e ficam salvos.
      - Quando a sessão termina, dá para abrir outra.
      - Nenhuma sessão começa antes de abrir a aba.
protected:
  - Tests/App/Terminal/TerminalTests.swift
---
Faça a aba Terminal. Leia `CLAUDE.md`, `docs/MODELO.md`, a função `term()` em `docs/prototipo/index.html` e o teste `Tests/App/Terminal/TerminalTests.swift`.

A biblioteca SwiftTerm já é um alvo do projeto (`import SwiftTerm`), com o código em `Vendor/SwiftTerm`. Confira ali os nomes exatos e não mude nada nela. Ela tem um tipo `Color`, que conflita com o do SwiftUI: use a biblioteca só em `ShellSession.swift`.

Mude só `Sources/Palma/Features/Terminal/*` e `Sources/Palma/Tabs/TerminalTab.swift`.

```swift
@MainActor protocol TerminalSession: AnyObject {
    var view: NSView { get }
    var onEnd: () -> Void { get set }
    func send(_ text: String)
    func stop()
}
// ShellSession.swift
final class ShellSession: TerminalSession {
    init(shell: String = <shell do usuário>, arguments: [String] = ["-l"], folder: URL = <pasta do usuário>)
    var text: String { get }   // o que está na tela, linha por linha
}
// TerminalModel.swift
init(context: FeatureContext, makeSession: @escaping @MainActor () -> TerminalSession = { ShellSession() })
@Published private(set) var session: TerminalSession?
@Published private(set) var hasEnded: Bool
@Published private(set) var favorites: [String]
func start()                 // só libera open(); não abre sessão
func open()                  // cria a sessão se não houver; antes de start() não faz nada
func run(_ command: String)  // envia o comando e "\r"
func stop()
func addFavorite(_ command: String)
func removeFavorite(_ command: String)
```
Mantenha `isFocused` e `onFocusChange`, criados pela base: `NotchController` os usa para deixar o Esc com o terminal.

- **Sessão:** use `LocalProcessTerminalView`. O shell vem da conta do usuário (`getpwuid`), com `/bin/zsh` como reserva. O app aberto pelo Finder tem um ambiente pobre: defina `TERM=xterm-256color`, um `LANG` em UTF-8 e `HOME`, e deixe o login do shell montar o `PATH`. Comece na `folder`, mesmo que esta versão da biblioteca não tenha essa opção.
- **Vida:** a sessão e a tela dela ficam no modelo. Fechar o notch ou trocar de aba só tira a tela da janela. Ao sair do app (`willTerminateNotification`), chame `stop()`, que encerra o processo. `onEnd` pode chegar depressa, inclusive antes de alguém o definir: nesse caso, avise assim que for definido.
- **Duas telas:** a tela do terminal só cabe em uma janela por vez; a última aba aberta fica com ela. Não pode quebrar.
- **Teclado:** o painel não ativa o app. Ao abrir a aba ou clicar nela, torne a janela a principal do teclado e dê o foco ao terminal. Atualize `isFocused` ao ganhar e perder o foco e ao sair da janela, chamando `onFocusChange` só na mudança. Command+C e Command+V devem funcionar.
- **Texto pela metade:** depois de uma tecla, chame `setNotchTyping(true)` (veja `DevTab.swift`), para o notch não fechar no meio de um comando. Depois de Enter ou Control+C, e quando a aba sai, `false`.
- **Favoritos:** padrão `npm test`, `npm run build`, `git status` e `ls`, salvos em `context.store`, chave `terminal.favorites`. Tire espaços e quebras de linha das pontas; ignore vazios e repetidos.
- **Aba:** botões dos favoritos em uma linha que rola, e o terminal embaixo com fundo `#0e0e10`, letra monoespaçada 13 e cantos de 14. Com `hasEnded`, mostre "Sessão encerrada" e o botão "Abrir outra". `static let height` entre 200 e 260. Botões com nomes para o VoiceOver.
- **Ajustes (`TerminalSettings`):** uma seção "Terminal" com a lista de favoritos, "Remover" em cada um e um campo para adicionar.
- Nada do terminal vai para logs. Parado, nada de timers.
