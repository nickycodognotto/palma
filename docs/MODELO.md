# Palma: modelo do app (2026-12-27)

Entrada para o Arquiteto do Octtum. O protótipo em `docs/prototipo/index.html` é a referência de visual e de comportamento.
Itens marcados com **(proposta)** ainda não foram confirmados pelo dono do projeto.

## Princípios
- Funciona em qualquer Mac: com notch, sem notch, com menu escondido, tela cheia e monitor externo.
- Preto puro; cor só nos avisos, na capa da música e em pequenos indicadores.
- Uma única forma que se transforma. Respeita "Reduzir movimento" e quase não usa CPU parada.
- Código aberto, sem fins comerciais, instalação fácil.

## Estados
| Estado | Comportamento |
|---|---|
| Repouso | Só o notch. Altura: a real no Mac com notch; a da barra de menu no Mac sem notch; 28 px com o menu escondido |
| Atividade | Capa da música, cafezinho, timer ou agente trabalhando, nas laterais |
| Aviso | Uma linha, com botões; o contorno acende na cor da origem. Pergunta e permissão ficam até a resposta |
| Aberto | Painel com abas |

- Abre ao passar o mouse (espera de 0,14 s). Fecha 0,7 s depois que o mouse sai. Não fecha enquanto há texto digitado.
- Reabre na última aba escolhida. Avisos e arquivos arrastados nunca mudam a aba salva.
- O conteúdo nunca aparece fora do corpo preto: é recortado pelo formato do notch durante toda animação. Ao crescer, o preto vem antes e o conteúdo depois; ao encolher, o conteúdo some primeiro e nunca há bounce, nem ao voltar do painel aberto para o Caps Lock ou outro aviso. Conteúdo novo do notch usa `sized` e a transição `notchContent`, em `NotchView.swift`.
- O símbolo de Agentes é o robozinho do protótipo (`TabIcon`).
- Horário: só com o notch aberto, no topo do painel.
- Caps Lock: enquanto estiver ligado, o notch fechado mostra "Caps Lock" no lugar da música e do resto. Outros avisos passam por cima e ele volta. Com o painel aberto, vira um ícone no topo.
- Bateria: símbolo que enche conforme a porcentagem, no topo do painel; verde carregando, amarelo no modo Pouca Energia, vermelho até 20%.
- Volume do Mac aparece dentro da faixa do notch, sem descer. Com a permissão de Acessibilidade, o aviso da Apple não aparece junto.
- Comando ou pergunta em aviso nunca é cortado: o texto quebra linha.

## Abas
Todas podem ser ligadas, desligadas e reordenadas.

1. **Início:** música sempre visível (parada, mostra a última faixa), timer e alarme. Só apps de música contam: navegador e WhatsApp não aparecem no tocador nem na tela de bloqueio (no mixer, sim).
2. **Agentes:** Claude Code, Codex e Octtum, com projeto, tarefa e estado; permitir ou negar ali mesmo; cota do Claude de 5 horas e semanal.
3. **Bandeja:**
   - Arquivos: guarda atalhos, não cópias; sem limite; saem ao arrastar para fora.
   - Prints da tela (Command+Shift+3 ou 4) entram sozinhos; vários seguidos viram um aviso só.
   - Área de transferência: 20 itens entre textos e imagens, sem expirar por tempo, com busca. Fixados contam nos 20, não saem sozinhos, e são no máximo 10 (proposta). Repetido volta ao topo. Senhas sigilosas não entram.
4. **Notas:** escreve no Obsidian, com escolha do destino.
5. **Café:** impede o Mac de dormir (`caffeinate`): 15 min, 30 min, 1 h, 2 h, 5 h, sem limite ou até os agentes terminarem. Opção de deixar a tela apagar. Xícara no notch fechado.
6. **Terminal:** a sessão continua viva com o notch fechado; botões de comandos favoritos.
7. **Dev** (em teste; pode perder partes):
   - Portas: o que roda em cada porta local, com abrir e encerrar.
   - GitHub: PRs com testes quebrados, prontos ou esperando revisão, com avisos.
   - Projetos: ramo atual, mudanças sem commit e abrir no VS Code.
   - Converter: JSON, Base64, UUID, data e cor.
8. **Som:** volume e mudo por app. Mostra os apps abertos que usam som, mesmo parados.
9. **Sistema:** CPU, memória, rede e disco.

## Tela de bloqueio
Entra antes do lançamento, em um módulo separado. Desligada por padrão **(proposta)**, com o relógio Clássico.
- Música em foco: capa grande, fundo com as cores da capa, título, progresso e controles.
- Bateria no canto de cima, quando o Palma cobre a da Apple.
- Relógio próprio, escolhido nos Ajustes com prévia: estilo, tamanho, altura, grossura e cor (branco, cor da capa ou outra). Fica fixo; só muda se a pessoa trocar.
- Estilos: Clássico, Redondo, Fino, Largo, Alto, Terminal, Itálico, Empilhado, iPhone e Condensado. Os dois últimos usam os números dos relógios da Apple.
- Efeito de vidro opcional no relógio, em qualquer estilo.
- Fundo da música à escolha: cores da capa (padrão), capa desfocada ou capa ampliada.
- Controles da música: escuro (padrão), transparente ou sem fundo.
- Tudo pode ser ligado, desligado e personalizado nos Ajustes: a função inteira, relógio, data, capa, fundo e controles.
- O fundo com as cores da capa cobre a tela toda; o papel de parede não aparece em volta da música.
- A senha e o Touch ID vêm primeiro: o app nunca recebe o teclado, e mexer no mouse ou digitar abre um espaço suave em volta da senha, ainda com a cor da capa.
- Espaço folgado entre o relógio, a bateria e a capa.
- Nunca mostra notas, itens copiados, arquivos, terminal nem o texto dos avisos.
- Usa uma parte interna do macOS (SkyLight), que pode mudar: se falhar, aparece a tela normal da Apple.

## Ajustes
Janela do próprio app: tela de bloqueio, abas, o que aparece com o notch fechado, avisos por origem, abrir ao passar o mouse, volume do Mac no notch e prints na Bandeja.

## Avisos do sistema
- Comando demorado terminou, em qualquer terminal (por um gancho no shell).
- Bateria e energia: carregando (com tempo até encher), fora da tomada, bateria em 20% (com botão para poupar energia) e modo Pouca Energia.
- Outros: fones conectados, Wi-Fi caiu, disco quase cheio e Foco ligado.
- Risco: ligar o modo Pouca Energia pode exigir senha de administrador; se exigir, o botão abre os Ajustes do Sistema.

## Animações (aprovadas)
```swift
extension Animation {
    static let notchOpen = Animation.spring(response: 0.25, dampingFraction: 1.00)
    static let notchClose = Animation.spring(response: 0.20, dampingFraction: 1.00)
    static let notchNotice = Animation.spring(response: 0.58, dampingFraction: 0.68)
    static let notchTab = Animation.spring(response: 0.42, dampingFraction: 1.00)
}
```

## Base técnica
- Swift nativo (SwiftUI + AppKit) e licença MIT (decididos).
- macOS 14.4+, Apple Silicon e Intel (proposta).
- Não copiar código do Atoll, que é GPL.
- Outros apps avisam por um comando, como `palma notify "Pronto"`. Claude Code e Codex, por hooks.
- Instalação por `.dmg` e um repositório Homebrew próprio; conta Apple Developer (US$ 99/ano) só na divulgação.

## Riscos
- Ler a música atual depende de um contorno desde o macOS 15.4 (`mediaremote-adapter`): isolar em um módulo.
- Volume por app exige macOS 14.4+ e permissão de gravação de áudio.
- Não há meio oficial de ler notificações de outros apps.
- Sem assinatura da Apple, o usuário precisa liberar o app nos Ajustes, e permissões podem ser pedidas de novo a cada versão.
- O print só vira arquivo depois que a miniatura do macOS some (uns 5 s), e a pasta pede permissão.
- Cota do Claude: descobrir uma fonte permitida, sem reutilizar o login do Claude Code.

## Ordem de construção
O primeiro lançamento público sai com **tudo** o que está neste modelo. As etapas abaixo são internas.

1. **Base:** encaixe, estados, animações, abas, aba salva e Ajustes. Em sequência, com o dono do projeto aprovando no olho.
2. **Dia a dia:** música, agentes e avisos, bandeja de arquivos, timers e terminal.
3. **Complementos:** área de transferência, prints, café, notas, sistema, horário, bateria, avisos do sistema, Caps Lock e aba Dev.
4. **Som e tela de bloqueio:** volume por app, volume do Mac e a música com a tela bloqueada.
5. **Lançamento:** instalador, página e divulgação.

Depois do lançamento: assistente pessoal morando no notch, temas e extensões.
