---
id: headphone-charge
title: Carga dos fones ao conectar
depends_on: [shared-base]
acceptance:
  - name: carga dos fones
    command: bash scripts/test-app.sh Headphones && bash scripts/test-app.sh System
    proves:
      - Ao conectar, o aviso mostra a carga dos fones e do estojo.
      - Se o Mac não informar a carga, o aviso aparece sem ela.
      - A leitura acontece uma vez, só quando um fone Bluetooth conecta.
      - A aba Sistema e os outros avisos continuam como antes.
protected:
  - Tests/App/Headphones/HeadphonesTests.swift
---
O aviso de fones conectados já existe. Acrescente a carga, quando o Mac informar. Leia `CLAUDE.md` e `Tests/App/Headphones/HeadphonesTests.swift`.

Mude só `Packages/SystemStats/Sources/SystemStats/HeadphoneCharge.swift` (novo) e, em `Sources/Palma/Features/System/`, `SystemModel.swift`, `SystemWatcher.swift` e, se quiser, um arquivo novo para rodar o programa.

```swift
// SystemStats
public struct HeadphoneCharge: Equatable, Sendable {
    public var buds: Int?   // o menor entre os dois lados, ou o valor único
    public var box: Int?    // o estojo
    public init(buds: Int?, box: Int?)
    public static func parse(_ data: Data, name: String) -> HeadphoneCharge?   // nil sem nenhuma carga
    public var label: String   // "Fones 90%, estojo 65%", "Fones 80%" ou "Estojo 65%"
}
// SystemModel
init(context: FeatureContext, readBluetooth: @escaping @Sendable () async -> Data? = <programa de verdade>)
func headphonesConnected(name: String, isBluetooth: Bool) async
```
- **Formato:** `SPBluetoothDataType[0].device_connected` é uma lista de objetos com uma chave, o nome do aparelho. As cargas são textos como `"90%"`: `device_batteryLevelLeft`, `device_batteryLevelRight`, `device_batteryLevelMain` e `device_batteryLevelCase`. Ignore `device_not_connected`. Compare nomes sem diferenciar espaços especiais (os da Apple usam espaço não separável e apóstrofo curvo).
- **Leitura:** `/usr/sbin/system_profiler SPBluetoothDataType -json`, direto, sem shell e fora da thread principal, com limite de 10 segundos. Espere cerca de 2 segundos antes, porque a carga demora a chegar. Falha ou demora dá `nil`.
- **Aviso:** o mesmo de hoje ("AirPods conectado"), com `label` no detalhe ou "Fones de ouvido" sem carga. Mantenha `headphonesConnected(name:)`, que os testes antigos usam.
- Fones com fio não leem nada. `SystemWatcher` passa se é Bluetooth e continua lembrando, em silêncio, do que já estava conectado ao abrir o app. Se o fone sair ou outro entrar durante a leitura, não mostre o aviso velho.
- Só leia quando um fone conectar: sem timer e sem leitura ao abrir. O resultado não vai para logs nem para o disco.
