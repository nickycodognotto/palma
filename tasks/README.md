---
all_tests: "bash scripts/test-all.sh && for d in Tests/App/*/; do bash scripts/test-app.sh \"$(basename \"$d\")\" || exit 1; done"
run_all_tests: false
---
# Palma: o que faltava

Completa o Palma com Terminal, aviso de comando demorado, volume por app, prints na Bandeja, resposta aos pedidos do Claude Code, cota do Claude, som no timer e no alarme, carga dos fones, pedidos de revisão e estados do Octtum. São 11 tarefas: a base vem primeiro, e as outras dez podem andar ao mesmo tempo.

## Antes de começar: dois passos seus
O Arquiteto não roda comandos nem muda arquivos que já existem, e as tarefas não mudam `scripts/`. Por isso, os dois passos são seus. Faça-os no ramo `main` e salve em um commit antes de as tarefas começarem.

**1. Baixar a SwiftTerm**, na pasta do projeto:
```sh
git clone --depth 1 --branch v1.2.5 https://github.com/migueldeicaza/SwiftTerm Vendor/SwiftTerm
rm -rf Vendor/SwiftTerm/.git
```
Não deu para conferir daqui a versão nem a licença. Veja se `Vendor/SwiftTerm/LICENSE` diz MIT. Se a versão v1.2.5 não existir, avise o Arquiteto antes de trocar: as mais novas podem pedir o Xcode.

**2. Textos das permissões**, em `scripts/bundle.sh`, logo abaixo da linha `NSHighResolutionCapable`:
```xml
<key>NSAudioCaptureUsageDescription</key><string>O Palma ajusta o volume de cada app. O som não é gravado nem sai do Mac.</string>
<key>NSDesktopFolderUsageDescription</key><string>O Palma guarda na Bandeja os prints salvos na Mesa.</string>
```
Sem a primeira linha, o macOS não pede a permissão de áudio, e o Som não funciona.

## Escolhas feitas
- Comando demorado: 30 segundos ou mais. Programas como vim e claude não avisam.
- Pedido do Claude sem resposta em 60 segundos vai para o terminal. Perguntas de múltipla escolha e aprovação de plano ficam sempre lá.
- Pedidos do Claude, cota e comando demorado têm cada um seu botão nos Ajustes, e nada é instalado sem ele.
- Prints já vêm ligados, como no modelo. Por isso, o macOS pode pedir acesso à Mesa ao abrir o app.
- O volume por app vai de 0 a 100%, sem reforço.
- Revisões: todos os seus repositórios no GitHub, lidos a cada 5 minutos.
- Octtum: `palma notify "Texto" --source octtum --detail projeto --state working` ou `waiting`.

## O que você confere no fim
Os testes não ouvem som, não pedem permissões nem abrem o Claude Code. No `Palma.app`, confira o Som, os prints, os fones, um pedido real do Claude e o teclado no Terminal, inclusive o Esc. Sem assinatura da Apple, o macOS pode pedir as permissões de novo a cada versão gerada.

## Ficou de fora
- Aviso de Foco: o macOS exige uma permissão especial da Apple.
- "Permitir sempre" pelo notch: criar regras permanentes continua no terminal.
- Permitir ou negar pedidos do Codex: o pedido foi só para o Claude Code.
- Comando demorado em bash ou fish: o gancho é só para zsh.
- Volume acima de 100%.
- Instalador, página e divulgação: são a próxima etapa do modelo.
