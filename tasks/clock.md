---
id: clock
title: "Timer e alarme no Início"
depends_on: [base]
acceptance:
  - name: "testes do timer e do alarme"
    command: bash scripts/test-app.sh Clock
    proves:
      - "O timer avisa quando acaba, e o botão de mais 5 minutos recomeça a contagem."
      - "O alarme toca uma vez no horário e continua marcado depois de reabrir o app."
      - "Um timer em andamento continua valendo depois de reabrir o app."
protected:
  - Tests/App/Clock/**
  - scripts/test-app.sh
timeout_minutes: 45
verify_timeout_minutes: 20
---
Faça o cartão de timer e alarme da aba Início. Leia `CLAUDE.md`, `docs/MODELO.md` e, em `docs/prototipo/index.html`, `V.home`, `#digits` e `EV.timer`.

Mude só `Sources/Palma/Features/Clock/`. O cartão já aparece em `HomeTab`, ao lado da música, que é de outra tarefa.

```swift
final class ClockModel: ObservableObject {
    @Published private(set) var countdown: Countdown?      // do pacote Clock; nil sem timer
    @Published private(set) var alarm: Alarm               // 18:30 até a pessoa trocar
    @Published private(set) var isAlarmOn: Bool            // começa desligado
    func startTimer(seconds: Double); func stopTimer(); func pauseTimer(); func resumeTimer()
    func setAlarm(hour: Int, minute: Int); func setAlarmOn(_ isOn: Bool)
    func check()                                           // dispara o que já venceu
}
```
- A hora vem sempre de `context.now()`. Tudo fica salvo em `context.store` e é lido no `init`, que não dispara nada.
- `start()` chama `check()` e agenda um único disparo para o próximo vencimento, refeito a cada mudança, quando o Mac acorda e quando o relógio do sistema muda. Sem timer nem alarme, nada fica agendado.
- Timer vencido: tira o `countdown` e publica um aviso de `source` `"timer"`, título `Tempo esgotado`, detalhe `Hora de uma pausa` e botões `+5 min` e `Parar`. O primeiro começa um timer de 300 segundos. Pausado, nunca vence.
- Alarme no horário: aviso de `source` `"timer"`, título `Alarme`, detalhe `18:30` e botão `Ok`. Toca uma vez por dia, enquanto estiver ligado. Se o app estava fechado ou o Mac dormia há mais de 10 minutos do horário, espere o do dia seguinte. Trocar a hora vale a partir do próximo horário.

`ClockCard(model:)`: tempo restante com `Countdown.label`; sem timer, `0:00` com os atalhos `5 min`, `25 min` e `1 h` e um jeito simples de escolher outro tempo; com timer, `Pausar` ou `Continuar` e `Parar`. Embaixo, o horário do alarme, que pode ser trocado ali mesmo, e o interruptor. Os números andam com `TimelineView` só enquanto o cartão está visível e o timer corre. Cabe em 118 pt de altura e em cerca de 290 pt de largura. Botões com nome para o VoiceOver.
