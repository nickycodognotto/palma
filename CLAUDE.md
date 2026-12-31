# Palma: regras do projeto

App de notch para macOS. O que ele faz: `docs/MODELO.md`. Visual e comportamento: `docs/prototipo/index.html`.

## Estrutura
- `Packages/<Nome>`: regras de cada função, sem tela, com testes. Não dependem umas das outras.
- `Sources/Palma`: o app (SwiftUI + AppKit). Só ele fala com janelas e permissões.
- `specs/`: planos do Octtum.

## Comandos
- `scripts/test.sh <Pacote>`: testes de um pacote. `scripts/test-all.sh`: todos, e o app.
- `scripts/check-app.sh`: compila o app e confere os tamanhos. `scripts/bundle.sh`: gera `dist/Palma.app`. `scripts/dmg.sh`: gera o instalador, com a versão de `VERSION`.
- `swift test` direto falha sem o Xcode; use os scripts.

## Regras
- Swift nativo, macOS 14.4 ou mais novo, Apple Silicon e Intel. Sem dependência externa sem aprovação.
- Nunca copiar código do Atoll nem de outro projeto GPL. O Palma é MIT.
- Nenhum dado sai do Mac. Sem telemetria. A busca de versão nova só lê a página pública do GitHub, ao abrir os Ajustes. Conteúdo copiado e notas nunca vão para logs.
- Nunca reutilizar o login do Claude Code nem de outro programa.
- Parado, o app não gasta CPU: nada de timer rodando sem motivo.
- Respeitar "Reduzir movimento" e VoiceOver.
- Código e nomes em inglês. Textos do app, documentação e conversa em português.
- Não mudar testes para fazê-los passar.
