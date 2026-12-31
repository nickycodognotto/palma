<img src="docs/logo/palma.svg" width="112" alt="Logo do Palma: o notch com um rosto que pisca">

# Palma

**Tudo na palma da mão, no topo da tela do Mac.**

O Palma transforma o notch em um painel para quem programa. Funciona em Macs com notch, sem notch e com a barra de menu escondida.

> Em desenvolvimento. Ainda não há versão para baixar.

## O que vai ter
- **Início:** música, timer e alarme.
- **Agentes:** Claude Code, Codex e Octtum avisam quando terminam ou precisam de você.
- **Bandeja:** arquivos, prints da tela e os últimos 20 itens copiados.
- **Notas:** escreva direto no Obsidian.
- **Café:** o Mac fica acordado pelo tempo que você escolher.
- **Terminal:** a sessão continua viva com o notch fechado.
- **Dev:** portas abertas, PRs, projetos e conversões.
- **Som** e **Sistema:** volume por app, CPU, memória, rede e disco.

Dá para desligar e reordenar cada aba. Nenhum dado sai do seu Mac.

## Ver o protótipo
Abra `docs/prototipo/index.html` no navegador.

## Desenvolver
Precisa de macOS 14.4 ou mais novo e das ferramentas de linha de comando da Apple (`xcode-select --install`). O Xcode não é necessário.

```sh
scripts/test-all.sh     # testes
scripts/bundle.sh       # gera dist/Palma.app
```

Se houver um certificado de assinatura chamado `Palma Dev` nas Chaves do Mac, o `bundle.sh` usa ele, e o macOS mantém as permissões entre as versões. Sem ele, funciona igual, mas as permissões podem ser pedidas de novo.

O app é construído pelo Octtum, a partir dos planos em `specs/`. Regras do projeto: `CLAUDE.md`. Modelo completo: `docs/MODELO.md`.

## Licença
MIT
