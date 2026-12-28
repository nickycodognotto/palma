import AppKit
import SwiftUI

setvbuf(stdout, nil, _IOLBF, 0)
let began = Date()
func log(_ s: String) { print(String(format: "%6.1fs  %@", Date().timeIntervalSince(began), s)) }

/// The private part of macOS that puts a window above the lock screen.
struct Sky {
    typealias Main = @convention(c) () -> Int32
    typealias Create = @convention(c) (Int32, Int32, Int32) -> Int32
    typealias Level = @convention(c) (Int32, Int32, Int32) -> Int32
    typealias Show = @convention(c) (Int32, CFArray) -> Int32
    typealias Add = @convention(c) (Int32, Int32, CFArray, Int32) -> Int32
    let id: Int32, space: Int32, add: Add
    init?() {
        guard let h = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_NOW) else { return nil }
        func f<T>(_ n: String, _: T.Type) -> T? { guard let p = dlsym(h, n) else { log("falta \(n)"); return nil }; return unsafeBitCast(p, to: T.self) }
        guard let main = f("SLSMainConnectionID", Main.self), let create = f("SLSSpaceCreate", Create.self), let level = f("SLSSpaceSetAbsoluteLevel", Level.self),
              let show = f("SLSShowSpaces", Show.self), let add = f("SLSSpaceAddWindowsAndRemoveFromSpaces", Add.self) else { return nil }
        id = main(); space = create(id, 1, 0); self.add = add
        let a = level(id, space, 400), b = show(id, [space] as CFArray)
        log("SkyLight: espaço \(space), nível \(a), mostrar \(b)")
        if space == 0 { return nil }
    }
    func raise(_ w: NSWindow) { log("janela acima do bloqueio: \(add(id, space, [w.windowNumber] as CFArray, 7))") }
}

final class Model: ObservableObject {
    @Published var yielding = false
    @Published var playing = true
    @Published var style = 0
    @Published var now = Date()
    var clock: Font { [.system(size: 104, weight: .semibold, design: .serif), .system(size: 100, weight: .bold, design: .rounded), .system(size: 100, weight: .thin, design: .default)][style % 3] }
}

struct Cover: View {
    var body: some View {
        GeometryReader { g in
            ZStack {
                LinearGradient(colors: [Color(red: 0.23, green: 0.11, blue: 0.30), Color(red: 0.96, green: 0.41, blue: 0.36), Color(red: 1, green: 0.76, blue: 0.5)], startPoint: .top, endPoint: .bottom)
                Circle().fill(Color(red: 1, green: 0.94, blue: 0.79)).frame(width: g.size.width * 0.46).offset(y: g.size.height * 0.08)
                Ellipse().fill(Color(red: 0.36, green: 0.13, blue: 0.33)).frame(width: g.size.width * 1.5, height: g.size.height * 0.6).offset(x: -g.size.width * 0.2, y: g.size.height * 0.5)
                Ellipse().fill(Color(red: 0.2, green: 0.07, blue: 0.2)).frame(width: g.size.width * 1.3, height: g.size.height * 0.5).offset(x: g.size.width * 0.3, y: g.size.height * 0.56)
            }.frame(width: g.size.width, height: g.size.height).clipped()
        }
    }
}

struct Scene: View {
    @ObservedObject var m: Model
    let size: CGSize
    var body: some View {
        ZStack(alignment: .top) {
            ZStack {
                LinearGradient(colors: [Color(red: 0.17, green: 0.08, blue: 0.24), Color(red: 0.55, green: 0.2, blue: 0.33), Color(red: 0.86, green: 0.38, blue: 0.35)], startPoint: .top, endPoint: .bottom)
                RadialGradient(colors: [Color(red: 1, green: 0.66, blue: 0.45).opacity(0.55), .clear], center: UnitPoint(x: 0.78, y: 0.6), startRadius: 0, endRadius: size.width * 0.42)
                RadialGradient(colors: [Color(red: 0.36, green: 0.13, blue: 0.45).opacity(0.8), .clear], center: UnitPoint(x: 0.12, y: 0.5), startRadius: 0, endRadius: size.width * 0.4)
            }
                // Covers the whole screen. Any touch opens a soft gap around the password, still tinted by the cover.
                .mask(ZStack(alignment: .bottom) {
                    Color.black
                    Ellipse().fill(.black).frame(width: 420, height: 230).blur(radius: 50).offset(y: 40).opacity(m.yielding ? 0.52 : 0).blendMode(.destinationOut)
                }.compositingGroup())
            VStack(spacing: 0) {
                Text(m.now, format: .dateTime.weekday(.wide).day().month(.wide)).font(.system(size: 20, weight: .semibold))
                Text(m.now, format: .dateTime.hour().minute()).font(m.clock)
            }.environment(\.locale, Locale(identifier: "pt_BR")).foregroundStyle(.white.opacity(0.92)).padding(.top, size.height * 0.07)
            Cover().frame(width: 250, height: 250).clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous)).shadow(color: .black.opacity(0.4), radius: 30, y: 16)
                .scaleEffect(m.yielding ? 0.86 : m.playing ? 1 : 0.92, anchor: .bottom).padding(.top, size.height * 0.36)
        }.frame(width: size.width, height: size.height, alignment: .top).animation(.spring(response: 0.42, dampingFraction: 1), value: m.yielding).animation(.spring(response: 0.42, dampingFraction: 0.8), value: m.playing)
    }
}

struct Controls: View {
    @ObservedObject var m: Model
    func key(_ i: String, _ n: String, _ act: @escaping () -> Void = {}) -> some View {
        Button { log("CLIQUE em \(n)"); act() } label: { Image(systemName: i).font(.system(size: 20, weight: .semibold)).frame(width: 52, height: 40).contentShape(Rectangle()) }.buttonStyle(.plain)
    }
    var body: some View {
        VStack(spacing: 4) {
            Text("Música de exemplo").font(.system(size: 14, weight: .semibold))
            HStack(spacing: 14) { key("backward.fill", "voltar"); key(m.playing ? "pause.fill" : "play.fill", "tocar/pausar") { m.playing.toggle() }; key("forward.fill", "avançar") }
        }.foregroundStyle(.white).frame(width: 290, height: 84).background(.black.opacity(0.42), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

final class Panel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
    init<V: View>(_ r: NSRect, clicks: Bool, _ v: V) {
        super.init(contentRect: r, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isOpaque = false; backgroundColor = .clear; hasShadow = false; ignoresMouseEvents = !clicks; hidesOnDeactivate = false
        level = .screenSaver; collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary]
        let h = Host(rootView: v); h.frame = NSRect(origin: .zero, size: r.size); contentView = h
    }
}
final class Host<V: View>: NSHostingView<V> { override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true } }

@MainActor final class Test: NSObject, NSApplicationDelegate {
    let m = Model(); var sky: Sky?; var panels: [NSPanel] = []; var timer: Timer?; var lockedAt: Date?; var unlocks = 0
    func applicationDidFinishLaunching(_: Notification) {
        sky = Sky(); guard sky != nil else { log("ERRO: SkyLight não respondeu"); exit(2) }
        if CommandLine.arguments.contains("--smoke") {
            let p = Panel(NSRect(x: 0, y: 0, width: 1, height: 1), clicks: false, Color.clear); p.orderFrontRegardless(); sky!.raise(p)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { log("visível: \(p.isVisible)"); exit(0) }; return
        }
        let c = DistributedNotificationCenter.default()
        c.addObserver(self, selector: #selector(lock), name: .init("com.apple.screenIsLocked"), object: nil, suspensionBehavior: .deliverImmediately)
        c.addObserver(self, selector: #selector(unlock), name: .init("com.apple.screenIsUnlocked"), object: nil, suspensionBehavior: .deliverImmediately)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1800) { log("fim: 30 minutos"); exit(0) }
        log("PRONTO: pode bloquear a tela")
    }
    @objc func lock() {
        guard lockedAt == nil, let s = NSScreen.screens.first else { return }
        lockedAt = Date(); m.yielding = false; m.playing = true; m.now = Date(); m.style = unlocks; let f = s.frame
        log("BLOQUEOU, relógio estilo \(m.style % 3 + 1)")
        let a = Panel(f, clicks: false, Scene(m: m, size: f.size))
        let b = Panel(NSRect(x: f.midX - 145, y: f.maxY - f.height * 0.36 - 250 - 14 - 84, width: 290, height: 84), clicks: true, Controls(m: m))
        panels = [a, b]
        for p in panels { p.alphaValue = 0; p.orderFrontRegardless(); sky?.raise(p); NSAnimationContext.runAnimationGroup { $0.duration = 0.5; p.animator().alphaValue = 1 } }
        timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.watch() } }
    }
    func watch() {
        guard let t = lockedAt, Date().timeIntervalSince(t) > 1.2 else { return }
        if Int(Date().timeIntervalSince(t) * 10) % 10 == 0 { m.now = Date() }
        let idle = CGEventSource.secondsSinceLastEventType(.hidSystemState, eventType: CGEventType(rawValue: ~0)!)
        if idle < 0.3, !m.yielding { m.yielding = true; log("mouse ou teclado: abre espaço para a senha") }
        if idle > 5, m.yielding { m.yielding = false; log("parado: a música volta") }
    }
    @objc func unlock() {
        guard lockedAt != nil else { return }
        timer?.invalidate(); panels.forEach { $0.orderOut(nil) }; panels = []; lockedAt = nil; unlocks += 1; log("DESBLOQUEOU (\(unlocks) de 3)")
        if unlocks == 3 { log("fim: 3 testes"); exit(0) }
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
if let i = CommandLine.arguments.firstIndex(of: "--picture") {
    MainActor.assumeIsolated {
        let m = Model(), s = CGSize(width: 1408, height: 881)
        for (n, y) in [("cheia", false), ("senha", true)] {
            m.yielding = y
            let v = ZStack(alignment: .top) { LinearGradient(colors: [.green, .cyan, .yellow], startPoint: .topLeading, endPoint: .bottomTrailing); VStack(spacing: 8) { Circle().fill(.white).frame(width: 50); Text("Nicolas").foregroundStyle(.white); Capsule().fill(.white.opacity(0.45)).frame(width: 180, height: 30) }.padding(.top, s.height - 150); Scene(m: m, size: s); Controls(m: m).padding(.top, s.height * 0.36 + 264) }.frame(width: s.width, height: s.height)
            let r = ImageRenderer(content: v); r.scale = 1
            try! NSBitmapImageRep(cgImage: r.cgImage!).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[i + 1] + "/\(n).png"))
        }
    }
    exit(0)
}
let test = MainActor.assumeIsolated { Test() }
app.delegate = test
app.run()
