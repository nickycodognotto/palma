<img src="docs/logo/palma.svg" width="112" alt="Logo do Palma: o notch com um rosto que pisca">

# Palma

**Tudo na palma da mão, no topo da tela do Mac.**

O Palma transforma o notch em um painel para quem programa. Funciona em Macs com notch, sem notch e com a barra de menu escondida.

*A macOS notch app for programmers: agents, music, clipboard, terminal and more. The app is in Portuguese for now.*

![Aba Início, com a música e o timer](docs/imagens/inicio.png)

## Baixar
[**Palma.dmg**](https://github.com/nickycodognotto/palma/releases/latest/download/Palma.dmg), para macOS 14.4 ou mais novo.

1. Abra o arquivo e arraste o Palma para Aplicativos.
2. Abra o Palma. O macOS avisa que não conseguiu verificar o app, porque ainda não há certificado pago da Apple.
3. Vá em **Ajustes do Sistema → Privacidade e Segurança** e clique em **Abrir Mesmo Assim**.

## O que tem
- **Início:** a música do Spotify, do app Música e de outros players, timer e alarme.
- **Agentes:** o Claude Code, o Codex e o [Octtum](https://github.com/nickycodognotto/octtum) avisam quando terminam ou precisam de você. Dá para permitir ou negar os pedidos do Claude Code pelo notch e ver a cota do plano.
- **Bandeja:** arquivos, prints da tela e os últimos 20 itens copiados.
- **Notas:** escreva direto no Obsidian.
- **Café:** o Mac fica acordado pelo tempo que você escolher, ou até os agentes terminarem.
- **Terminal:** a sessão continua viva com o notch fechado.
- **Dev:** portas abertas, PRs, projetos e conversões.
- **Som:** volume e mudo por app.
- **Sistema:** CPU, memória, rede e disco.
- **Tela de bloqueio:** a capa da música ao fundo, controles com o tempo da faixa, bateria e relógios personalizáveis, inclusive com efeito de vidro. Começa desligada.

Dá para desligar e reordenar cada aba.

![Aba Agentes, com três sessões e a cota do Claude](docs/imagens/agentes.png)
![Aba Sistema, com CPU, memória, rede e disco](docs/imagens/sistema.png)
![Tela de bloqueio com o relógio e a capa da música](docs/imagens/bloqueio.png)

## Privacidade
O Palma não tem telemetria e não envia seus dados. Ao abrir os Ajustes, ele consulta no GitHub se há versão nova; dá para desligar ali mesmo. As funções que precisam de permissão só pedem quando você liga ou usa:

| Permissão | Para quê |
|---|---|
| Gravação de áudio do sistema | mudar o volume de cada app; o som não é gravado |
| Acessibilidade | mostrar o volume do Mac só no notch, sem o aviso da Apple |
| Pasta Mesa | guardar os prints na Bandeja |

A lista de PRs usa o `gh`, com a conta que você já tem nele. A tela de bloqueio usa uma parte interna do macOS, que pode mudar em uma atualização.

## Desenvolver
Precisa de macOS 14.4 ou mais novo e das ferramentas de linha de comando da Apple (`xcode-select --install`). O Xcode não é necessário.

```sh
scripts/test-all.sh     # testes
scripts/bundle.sh       # gera dist/Palma.app
scripts/dmg.sh          # gera o instalador, para Apple Silicon e Intel
```

Se houver um certificado de assinatura chamado `Palma Dev` nas Chaves do Mac, o `bundle.sh` usa ele, e o macOS mantém as permissões entre as versões. Sem ele, funciona igual, mas as permissões podem ser pedidas de novo.

O app é construído pelo Octtum, a partir dos planos em `specs/`. Regras do projeto: `CLAUDE.md`. Modelo completo: `docs/MODELO.md`. Protótipo: abra `docs/prototipo/index.html` no navegador.

## Licença
MIT. Inclui o [SwiftTerm](https://github.com/migueldeicaza/SwiftTerm) (MIT) e o [mediaremote-adapter](https://github.com/ungive/mediaremote-adapter) (BSD de 3 cláusulas).
