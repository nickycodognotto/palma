# Specs do Palma

Cada pasta é um plano do Octtum. Os testes já estão em `Packages/*/Tests` e não podem ser mudados pelos agentes.

| Etapa | Situação |
|---|---|
| `1-base` | Pronta para rodar. Termina com a aprovação visual do Nícolas |
| `2-modulos` | Pronta para rodar, antes ou depois da 1 |
| 3. Abas e permissões | A escrever com o Arquiteto depois que a base for aprovada |
| `4-tela-de-bloqueio` | Pronta para rodar, depois que a 1 estiver na `main`. A música de verdade chega com o player da etapa 3 |
| 5. Lançamento | A escrever: ícone do app a partir de `docs/logo/palma.svg`, instalador, página e vídeo |

## O que a etapa 3 precisa cobrir
- Ligar cada módulo à sua aba, seguindo o protótipo: Início, Agentes, Bandeja, Notas, Café, Dev e Sistema.
- Terminal com sessão viva e comandos favoritos; aviso de comando demorado por um gancho no shell.
- Permitir ou negar pedidos dos agentes pelo notch.
- Prints: vigiar a pasta certa e esperar a miniatura sumir.
- Volume do Mac no notch e volume por app, com a permissão de áudio.
- Avisos de fones, Wi-Fi, disco e Foco; botão de Pouca Energia.
- Música: incluir o `mediaremote-adapter` e conferir a licença.

## Em aberto
- Fonte permitida para a cota do Claude. Sem ela, a cota não entra.
