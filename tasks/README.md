---
all_tests: "scripts/test-all.sh"
run_all_tests: true
---
# Abas de verdade

Início com a música que está tocando, timer e alarme; Agentes; Bandeja; Notas; Café; Dev e Sistema. Também os avisos e o que aparece com o notch fechado.

São 12 tarefas. A base comum vem primeiro. Depois, dez podem ser feitas ao mesmo tempo, cada uma em seus próprios arquivos. O notch fechado vem por último, porque mostra a música, o timer, os agentes e o café.

## O que só o Nícolas confere no fim
Os testes conferem as regras e se a tela muda com os dados, mas não julgam a aparência. Com o `dist/Palma.app` aberto:
- comparar cada aba com o protótipo;
- tocar música em um player e no navegador;
- conectar o Claude Code em Ajustes, Conexões;
- arrastar um arquivo para dentro e para fora;
- digitar uma nota e ver que o notch não fecha.

## Decisões
- O `mediaremote-adapter` foi aprovado como dependência externa. A licença é conferida antes de incluir.
- O Claude Code só é conectado por um botão, com cópia de segurança das configurações. Para o Codex, os Ajustes mostram a linha para copiar.
- Do que foi copiado, só os itens fixados ficam salvos no Mac, a pedido, em um arquivo sem criptografia que só a própria conta lê. O resto some ao fechar o app.
- O macOS não avisa quando algo é copiado, então o app olha um contador uma vez por segundo. Isso para com a tela bloqueada ou apagada, ou com a Bandeja escondida.
- Os projetos da aba Dev e o cofre do Obsidian são escolhidos nos Ajustes.
- "Poupar energia" abre os Ajustes do Sistema, porque ligar o modo direto pode pedir senha.

## Ficou de fora
- Terminal, volume por app, prints na Bandeja e permitir ou negar pedidos dos agentes: próximo plano, a pedido.
- Aviso de comando demorado: depende do gancho no shell, que vem com o Terminal.
- Cota do Claude: ainda não há uma fonte permitida.
- Aviso de Foco ligado: o macOS não oferece um meio simples para apps sem assinatura.
- Carga dos fones: não há meio oficial de ler.
- Aviso de pedido de revisão no GitHub: a leitura pronta não diz quem deve revisar. O PR aparece como "Esperando revisão".
- Octtum trabalhando ou esperando: por enquanto ele só pode avisar que terminou, pelo comando `palma notify` com a origem `octtum`.
- Som no timer e no alarme: o protótipo tem só o aviso visual.
