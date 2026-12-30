---
id: long-command
title: Aviso de comando demorado
depends_on: [shared-base]
acceptance:
  - name: comando demorado
    command: bash scripts/test-app.sh LongCommand && bash scripts/check-app.sh
    proves:
      - O aviso mostra o comando, quanto durou e se falhou.
      - Um comando parado com Control+C não avisa.
      - No zsh, só comandos de 30 segundos ou mais avisam; vim e claude ficam de fora.
      - Nada é instalado antes do botão.
      - Remover devolve o arquivo do zsh exatamente como era.
protected:
  - Tests/App/LongCommand/LongCommandTests.swift
---
Avise quando um comando demorado terminar, em qualquer terminal com zsh. Leia `CLAUDE.md` e `Tests/App/LongCommand/LongCommandTests.swift`.

Mude só `Sources/Palma/Features/LongCommand/*`. A base já entrega o comando `palma command-finished --seconds N --status N` (o texto vai pela entrada padrão), chama `receive` quando ele chega e mostra `LongCommandSettings` nos Ajustes.

```swift
init(context: FeatureContext, helperPath: String = AgentsModel.helperPath)
@Published private(set) var isInstalled: Bool
func install() throws
func remove() throws
func receive(text: String, seconds: Double, status: Int)
```

## Aviso
- Origem `longCommand`. Título "Comando terminou" ou, com `status` diferente de 0, "Comando falhou". Detalhe: `npm run build, 2 min 14 s`. Sem botões.
- Duração sem frações: `45 s`, `2 min 14 s`, `1 h 5 min`.
- `status` 130 (Control+C) ou texto vazio: nenhum aviso. Tire espaços e quebras das pontas do texto.

## Gancho
Instalar faz duas coisas, sempre por `EditableFile` (da base), que guarda uma cópia e segue links:
1. Escreve `palma.zsh` em `context.folder`.
2. Acrescenta ao fim de `context.home/.zshrc` um bloco que só carrega esse arquivo, se ele existir:
```
\n# >>> palma >>>\n[ -r '<caminho>' ] && source '<caminho>'\n# <<< palma <<<\n
```
O bloco começa com uma quebra de linha própria, e remover tira tudo, inclusive ela: o arquivo volta byte a byte. Trabalhe com `Data`, porque o `.zshrc` pode não ser UTF-8. Instalar duas vezes não repete o bloco. Remover apaga também `palma.zsh`. `isInstalled` é verdadeiro com o bloco e o arquivo presentes. Escape caminhos com espaços e aspas simples.

O `palma.zsh`:
- Usa `zmodload zsh/datetime` e `add-zsh-hook`, sem apagar ganchos da pessoa.
- `_palma_preexec` guarda `$1` e põe `EPOCHREALTIME` em `_palma_started`.
- `_palma_precmd` lê `$?` antes de tudo. Sem comando guardado, não faz nada (Enter vazio, por exemplo). Com 30 segundos ou mais, manda o texto por `print -rn --` para o comando em segundo plano (`&!`), sem saída, sem atrasar o prompt e só se o programa existir. Segundos inteiros. Limpa o que guardou e devolve 0.
- Ignora programas interativos pela primeira palavra, depois de `sudo` e de atribuições como `A=1`: `vim nvim vi nano emacs less more man top htop btop ssh mosh tmux screen claude codex fzf lazygit`, e também shells e interpretadores sem argumentos.
- Variáveis e funções com prefixo `_palma_`. O comando nunca vai para arquivos nem logs.

## Ajustes
Seção "Comando demorado": o estado, o botão "Instalar" ou "Remover" e a explicação de que ele acrescenta uma linha ao `~/.zshrc`, vale para terminais abertos depois e guarda uma cópia do original. Fora do `Palma.app`, mostre "Para instalar, abra o Palma.app.". Em erro, diga que nada foi alterado. Siga o estilo de `AgentsSettings.swift`.
