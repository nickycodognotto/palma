---
id: app-volume
title: Volume e mudo por app
depends_on: [shared-base]
acceptance:
  - name: som por app
    command: bash scripts/test-app.sh Sound && bash scripts/check-app.sh
    proves:
      - Desligada, a função não toca no áudio, e por isso não pede permissão.
      - Cada app tem volume e mudo, e tirar o mudo volta ao volume de antes.
      - Os volumes escolhidos voltam quando o app reaparece.
      - Desligar devolve o som normal a todos os apps.
      - Se a permissão faltar, a função se desliga e nenhum app fica mudo.
protected:
  - Tests/App/Sound/SoundTests.swift
---
Faça a aba Som, com volume e mudo por app. Leia `CLAUDE.md`, a função `sound()` em `docs/prototipo/index.html` e `Tests/App/Sound/SoundTests.swift`.

Mude só `Sources/Palma/Features/Sound/*` e `Sources/Palma/Tabs/SoundTab.swift`. Os testes usam um mixer falso: **nunca** crie taps, grave áudio nem peça permissão nos testes ou ao desenhar a aba.

```swift
struct SoundApp: Identifiable, Equatable { let id: String; let name: String }   // id: bundle id
@MainActor protocol AppMixer: AnyObject {
    var onChange: () -> Void { get set }    // a lista de apps mudou
    var onBlocked: () -> Void { get set }   // o macOS não está entregando o som
    var apps: [SoundApp] { get }
    func begin() async throws               // aqui o macOS pede a permissão
    func setGain(_ gain: Double, for id: String)   // 0 a 1; 1 devolve o som normal
    func end()                              // desfaz tudo
}
// SoundModel
struct Row: Identifiable, Equatable { let id: String; let name: String; var volume: Double /* 0 a 100 */; var isMuted: Bool }
init(context: FeatureContext, makeMixer: @escaping @MainActor () -> AppMixer = { ProcessTapMixer() })
@Published private(set) var isOn: Bool
@Published private(set) var isBlocked: Bool
@Published private(set) var rows: [Row]      // por nome
func start()                                 // religa se estava ligada
func setOn(_ on: Bool) async
func setVolume(_ volume: Double, for id: String)
func setMuted(_ muted: Bool, for id: String)
```

## Modelo
- Desligada por padrão. O interruptor e os volumes ficam em `context.store` (`sound.enabled` e `sound.volumes`). O mixer só é criado ao ligar.
- Um app em 100% e sem mudo não é tocado: não chame `setGain` se ele nunca mudou. Ao aparecer um app com volume salvo, aplique-o.
- Se `begin` falhar ou `onBlocked` chegar: `end()`, `isOn` falso (também salvo) e `isBlocked` verdadeiro. Ligar de novo limpa `isBlocked`. `end()` também ao sair do app.

## Mixer de verdade (`ProcessTapMixer.swift`)
API do Core Audio do macOS 14.4: `CATapDescription`, `AudioHardwareCreateProcessTap` e um dispositivo agregado privado com o tap e a saída atual. Consulte a documentação e os cabeçalhos do SDK em vez de confiar na memória.
- Lista: `kAudioHardwarePropertyProcessObjectList`, só processos com saída de áudio ativa. Junte os processos auxiliares ao app principal (Chrome Helper é Chrome) e pule o Palma. Um app que parou de tocar continua na lista até fechar. Use avisos do Core Audio, sem timer.
- Só cria tap para app abaixo de 100% ou mudo. O tap silencia o original (`mutedWhenTapped`) e a rotina de áudio toca a cópia vezes o ganho. Nada de alocar memória, travar ou usar Swift assíncrono nessa rotina. Suavize as mudanças de ganho, para não estalar. Trate formatos intercalados ou não e as taxas de amostragem.
- O áudio nunca é gravado, salvo nem enviado.
- **Risco principal:** sem permissão, o macOS entrega só silêncio em vez de erro, e um tap que silencia deixaria o app mudo. Por isso, `begin` cria antes um tap que **não** silencia, para o pedido aparecer. Um app só passa a ser silenciado depois que chegou som diferente de zero dele. Se ele toca e só chega silêncio por 3 segundos, desfaça tudo e chame `onBlocked`. Pausa na música também dá silêncio: não conclua isso de um app cujo som já chegou alguma vez.
- Trocar a saída (fones, por exemplo) refaz os taps. Fechar o app, desligar ou sair do Palma destrói taps e dispositivos.
- Trabalho demorado fora da thread principal.

## Telas
- Aba ligada: duas colunas como no protótipo, com ícone, nome, controle deslizante (cor do app ou branca) e botão de mudo; mais apps rolam. Sem apps: "Nenhum app tocando agora.".
- Aba desligada: "Ajuste o volume de cada app. O macOS vai pedir permissão para acessar o áudio." e o botão "Ligar". Fora do `Palma.app` (`AgentsModel.isInsideApp`), no lugar do botão, "Para ligar, abra o Palma.app.": sem o texto da permissão no pacote, o pedido não aparece.
- `isBlocked`: "O macOS não liberou o áudio." e um botão que abre Ajustes do Sistema, Privacidade e Segurança.
- `SoundSettings`: seção "Som" com o mesmo interruptor.
- VoiceOver: "Volume de Spotify", com o valor, e "Silenciar Spotify".

## Texto da permissão
O pedido do macOS só aparece se o `Info.plist`, gerado por `scripts/bundle.sh`, tiver esta linha abaixo de `NSHighResolutionCapable`:
```xml
<key>NSAudioCaptureUsageDescription</key><string>O Palma ajusta o volume de cada app. O som não é gravado nem sai do Mac.</string>
```
Quem a acrescenta é a pessoa: `scripts/**` é protegido, então não mude esse arquivo. Os testes não dependem dela. Se ela faltar, diga isso no resumo final.

No resumo final, diga também que o som real precisa ser conferido à mão no `Palma.app`.
