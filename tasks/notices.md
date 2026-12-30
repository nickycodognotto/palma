---
id: notices
title: "Avisos no notch e avisos de energia"
depends_on: [base]
acceptance:
  - name: "testes dos avisos"
    command: bash scripts/test-app.sh Notices
    proves:
      - "Um texto longo aumenta o aviso em vez de ser cortado."
      - "O aviso desenhado muda conforme o que ele diz."
      - "Pôr e tirar da tomada, bateria em 20% e modo Pouca Energia geram o aviso certo, sem repetir."
protected:
  - Tests/App/Notices/**
  - scripts/test-app.sh
timeout_minutes: 60
verify_timeout_minutes: 20
---
Faça a aparência dos avisos e os avisos de bateria e energia. Leia `CLAUDE.md`, `docs/MODELO.md` e, em `docs/prototipo/index.html`, `#notice`, `showNotice`, `plug`, `lowBat` e `eco`. A fila (`NoticeCenter`), as origens (`NoticeSource`, `SourceMark`) e as ligações já existem.

Mude só `Sources/Palma/Features/Notices/NoticeView.swift` e `NoticeLayout.swift`, `Sources/Palma/Features/Power/PowerModel.swift` e arquivos novos nessas duas pastas.

## Aparência
- `NoticeView(center:)`: marca da origem, título, detalhe e botões na mesma linha, como no protótipo. O primeiro botão usa a cor da origem. O clique chama `center.act(indice)`. Com `count` maior que 1, mostre a quantidade.
- Nada é cortado: o detalhe quebra linha. `NoticeLayout.height(of:)` devolve 44 para um aviso de uma linha e para `nil`, e mais quando o texto precisa. Meça com a mesma fonte e a largura que sobra depois da marca e dos botões, na menor largura do aviso (360). No máximo 200; depois disso o texto rola.
- O contorno acende na cor da origem, seguindo a curva do `NotchShape`, por dentro do corpo preto, que é recortado. Com "Reduzir movimento", sem animação.
- O VoiceOver anuncia título e detalhe quando o aviso aparece, e os botões têm nome.
- O conteúdo do aviso nunca vai para logs.

## Energia
`PowerModel.changed(to: BatteryStatus?)` compara com a leitura anterior por meio de `Battery.news` do pacote `Power` e publica com `source` `"battery"`. A primeira leitura e `nil` não avisam.

| Mudança | Título | Detalhe |
|---|---|---|
| na tomada | `Carregando` | `50%, cheia em 1h30`; menos de uma hora, `50%, cheia em 40 min`; sem estimativa, `50%`; em 100%, `Bateria cheia` |
| fora da tomada | `Fora da tomada` | `Usando a bateria, 50%` |
| bateria baixa | `Bateria em 20%`, com a porcentagem real | `Ligue na tomada quando puder` |
| Pouca Energia ligada | `Modo Pouca Energia ligado` | `O Mac gasta menos e fica mais lento` |
| Pouca Energia desligada | `Modo Pouca Energia desligado` | `Desempenho normal de volta` |

O aviso de bateria baixa tem o botão `Poupar energia`, só quando o modo está desligado. Ele abre a página Bateria dos Ajustes do Sistema: ligar o modo direto pede senha de administrador.
