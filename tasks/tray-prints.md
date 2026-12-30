---
id: tray-prints
title: Prints entram sozinhos na Bandeja
depends_on: [shared-base]
acceptance:
  - name: prints na bandeja
    command: bash scripts/test-app.sh Screenshots && bash scripts/test-app.sh Tray
    proves:
      - Um print novo entra na Bandeja sozinho e mostra um aviso.
      - Prints antigos, outros arquivos e temporários ficam de fora.
      - Vários prints seguidos viram um aviso só, com a contagem.
      - Com a opção desligada, nada entra, nem depois ao religar.
      - A Bandeja continua funcionando como antes.
protected:
  - Tests/App/Screenshots/ScreenshotsTests.swift
---
Guarde na Bandeja os prints que o macOS salva. Leia `CLAUDE.md` e `Tests/App/Screenshots/ScreenshotsTests.swift`.

Mude só `Sources/Palma/Features/Screenshots/*`. A base já cria o modelo, chama `start()` e `preferencesChanged()` e entrega `TrayModel.keep(_:)`, que guarda sem aviso, e `NoticeCenter.contains(id:)`.

```swift
init(context: FeatureContext, tray: TrayModel, folder: URL? = nil)  // nil: a pasta do macOS
func start()
func stop()
func scan()
func preferencesChanged()
```
- **Pasta:** a preferência `location` do domínio `com.apple.screencapture` (`UserDefaults(suiteName:)`), com `~` expandido. Sem ela, ou se a pasta não existir, a Mesa. Leia de novo em `preferencesChanged()`. Só leia: nunca mude essa preferência.
- **`scan()`:** a primeira leitura só lembra os nomes; as seguintes tratam os nomes novos. Com `.screenshotsInTray` desligado, não lê nada e esquece os nomes, para a próxima leitura ser de novo a primeira. Se a pasta não puder ser lida, não faça nada.
- **O que é print:** `Screenshots.isScreenshot(fileName:)`, do pacote Shelf, ou o atributo estendido `com.apple.metadata:kMDItemIsScreenCapture`, que vale em qualquer idioma. Nomes que começam com ponto nunca entram.
- **Vigia:** `start()` faz a primeira leitura e observa a pasta com `DispatchSource` (escrita), sem timer. Com a opção desligada, não abra a pasta: assim o macOS não pede permissão. Se a pasta sumir ou for trocada, refaça a vigia na próxima chance, sem ficar tentando. `stop()` fecha tudo.
- **Aviso:** origem `tray`, um por print, na ordem em que foram tirados, todos com o mesmo `group`, para a fila juntá-los. Título "Print guardado" ou "3 prints guardados"; detalhe "Já está na Bandeja" ou "Já estão na Bandeja"; botão "Abrir", que chama `context.openTab(.tray)`. A contagem do título soma enquanto o último aviso ainda estiver na tela ou na fila; depois recomeça.
- O arquivo original nunca é movido nem apagado.
