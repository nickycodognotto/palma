# Specs do Palma

Cada pasta é um plano do Octtum. Os testes já estão em `Packages/*/Tests` e não podem ser mudados pelos agentes.

| Etapa | Situação |
|---|---|
| `1-base` | Feita |
| `2-modulos` | Feita. Os módulos já estão ligados ao app no `Package.swift`, ainda sem uso |
| 3. Abas e permissões | A escrever com o Arquiteto |
| `4-tela-de-bloqueio` | Feita; falta testar bloqueando o Mac. A música de verdade chega com o player da etapa 3 |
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
