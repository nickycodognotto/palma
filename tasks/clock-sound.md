---
id: clock-sound
title: Som no timer e no alarme
depends_on: [shared-base]
acceptance:
  - name: som do relógio
    command: bash scripts/test-app.sh ClockSound && bash scripts/test-app.sh Clock
    proves:
      - O timer e o alarme tocam uma vez quando chega a hora.
      - Apertar um botão do aviso para o som.
      - Com o som desligado, o aviso aparece em silêncio.
      - Com os avisos do timer desligados, também não há som.
      - Timer e alarme continuam funcionando como antes.
protected:
  - Tests/App/ClockSound/ClockSoundTests.swift
---
Toque um som quando o timer acaba ou o alarme chega. Leia `CLAUDE.md` e `Tests/App/ClockSound/ClockSoundTests.swift`.

Mude só `Sources/Palma/Features/Clock/ClockModel.swift` e `Sources/Palma/Features/Clock/ClockSound.swift`. A base já criou o interruptor `.clockSound` nos Ajustes e liga `context.ringClock` e `context.silenceClock` a `ClockSound` quando o app abre. Nos testes eles não tocam nada.

- `ClockModel`: ao mostrar o aviso do timer ou do alarme, chame `context.ringClock()` uma vez, só se `.clockSound` **e** `.noticeTimer` estiverem ligados. Em qualquer botão desses avisos ("+5 min", "Parar" ou "Ok"), chame `context.silenceClock()` uma vez. Não mude textos nem botões.
- `ClockSound`:
```swift
@MainActor enum ClockSound {
    static func makeSound() -> NSSound?   // um som do sistema, "Glass"
    static func ring()                    // toca três vezes seguidas e para sozinho
    static func silence()                 // para na hora
}
```
  Um novo `ring()` recomeça a contagem. Use o aviso de fim do próprio `NSSound` para repetir, sem timer. Guarde o som enquanto toca e solte depois. Sem o som do sistema, use `NSSound.beep()`.
