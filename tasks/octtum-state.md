---
id: octtum-state
title: Octtum trabalhando e esperando
depends_on: [shared-base]
acceptance:
  - name: estados do Octtum
    command: bash scripts/test-app.sh OcttumState && bash scripts/test-app.sh Agents && bash scripts/test.sh LocalLink
    proves:
      - O comando palma aceita trabalhando, esperando e terminou para o Octtum.
      - Trabalhando aparece na aba Agentes sem aviso; esperando mostra um aviso que fica até a resposta.
      - Quando o Octtum continua ou termina, o aviso antigo some.
      - Dois projetos ao mesmo tempo não se misturam.
      - O comando de antes, sem estado, continua valendo como terminou.
protected:
  - Tests/App/OcttumState/OcttumStateTests.swift
---
O comando `palma notify` já diz que o Octtum terminou. Faça-o aceitar também trabalhando e esperando. Leia `CLAUDE.md` e `Tests/App/OcttumState/OcttumStateTests.swift`.

Mude só `Packages/LocalLink/Sources/LocalLink/Command.swift` e, em `Sources/Palma/Features/Agents/`, `CommandLineClient.swift` (só o texto de uso), `AgentsModel.swift` e `AgentsSettings.swift`.

Uso:
```sh
palma notify "Aba Som" --source octtum --detail palma --state working
palma notify "Aprovar o plano?" --source octtum --detail palma --state waiting
palma notify "3 de 3 tarefas aprovadas" --source octtum --detail palma
```
- **Leitura:** `--state working|waiting|finished`, em qualquer ordem entre as opções, só com `--source octtum`; outro valor ou origem é erro. `working` e `waiting` viram o novo caso `Command.agent(source: String, state: String, project: String, message: String)`, com o título em `message` e `--detail` em `project`. `finished`, ou sem estado, continua sendo `.notify`.
- **Sessão:** a do Octtum passa a ser o projeto (ou `octtum`, se vazio), também em `.notify`. Assim, terminar encerra o trabalho certo.
- **Trabalhando:** atualiza a aba, o notch fechado e o café "até os agentes terminarem" (tudo já segue `sessions` e `onWorkingChange`), sem aviso, e tira o aviso de espera do mesmo projeto.
- **Esperando:** o mesmo aviso dos outros agentes: "Octtum precisa de você", detalhe `palma: Aprovar o plano?`, botão "Ok" e `waitsForAnswer`. Sem projeto, só a mensagem.
- **Terminou:** tira o aviso de espera do projeto e mostra o aviso de hoje, sem mudar.
- **Ajustes:** seção "Octtum" em `AgentsSettings`, com os três comandos acima usando `AgentsModel.quotedHelper`, prontos para copiar, como já é feito com o Codex. Fora do `Palma.app`, a mesma mensagem dele.
- As mensagens não vão para logs nem para o disco.
