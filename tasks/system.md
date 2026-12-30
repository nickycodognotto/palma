---
id: system
title: "Aba Sistema e avisos do Mac"
depends_on: [base]
acceptance:
  - name: "testes do sistema"
    command: bash scripts/test-app.sh System
    proves:
      - "CPU, memória, rede e disco livre aparecem com os números certos."
      - "Avisa quando o Wi-Fi cai, os fones conectam ou o disco está quase cheio, sem repetir."
      - "Só a primeira leitura fica sem aviso."
protected:
  - Tests/App/System/**
  - scripts/test-app.sh
timeout_minutes: 45
verify_timeout_minutes: 20
---
Mostre como está o Mac e avise do que importa. Leia `CLAUDE.md`, `docs/MODELO.md` e, em `docs/prototipo/index.html`, `V.sys`, `spark`, `.stats` e `SYS`. O pacote `SystemStats` já lê o Mac e faz as contas.

Mude só `Sources/Palma/Features/System/` e `Sources/Palma/Tabs/SystemTab.swift`.

```swift
final class SystemModel: ObservableObject {
    @Published private(set) var cpu: [Double]           // 0 a 1; as últimas 24
    @Published private(set) var memory: [Double]        // parte usada, 0 a 1; as últimas 24
    @Published private(set) var network: [Double]       // bytes por segundo, recebidos mais enviados; as últimas 24
    @Published private(set) var diskUsed: Double        // 0 a 1
    var cpuLabel: String { get }; var memoryLabel: String { get }
    var networkLabel: String { get }; var diskLabel: String { get }
    func record(_ sample: Sample, at date: Date)
    func wifiChanged(isConnected: Bool); func headphonesConnected(name: String); func diskChecked(free: UInt64)
}
```
- CPU e rede precisam de duas leituras; antes disso, as listas ficam vazias e o texto é `–`. `cpuLabel` é `50%`, `memoryLabel` é a memória usada, `networkLabel` é `3 MB/s` e `diskLabel` é o espaço livre, com `Stats.label`.
- Leia uma vez por segundo apenas enquanto a aba está visível. Ao reaparecer, recomece a comparação para não juntar o tempo em que ficou fechada.

| Quando | Aviso (`source` `"system"`) |
|---|---|
| Wi-Fi passou de conectado a desconectado | `Wi-Fi caiu`, detalhe `O Mac está sem Wi-Fi` |
| fones viraram a saída de som | `AirPods conectado`, com o nome recebido, detalhe `Fones de ouvido` |
| `Stats.diskIsAlmostFull` entre duas leituras | `Disco quase cheio`, detalhe `Restam 8 GB livres`, botão `Ver`, que chama `context.openTab(.system)` |

A primeira leitura de Wi-Fi e de disco não avisa. Em `start()`:
- Wi-Fi com `NWPathMonitor(requiredInterfaceType: .wifi)`. Só considere queda depois de 5 segundos fora e com o Wi-Fi ligado (CoreWLAN), para não avisar quando a pessoa desliga ou o Mac acorda.
- Fones com o aviso do CoreAudio para a saída padrão: dispositivo Bluetooth ou fone com fio. O que já estava conectado ao abrir não avisa.
- Disco com `NSBackgroundActivityScheduler` a cada 30 minutos, com tolerância, e ao acordar. Nenhum outro timer.

`SystemTab`: quatro cartões, `CPU`, `RAM`, `Rede` e `Livre`, com gráfico nos três primeiros e barra no disco. O VoiceOver lê nome e valor de cada cartão, não o gráfico.
