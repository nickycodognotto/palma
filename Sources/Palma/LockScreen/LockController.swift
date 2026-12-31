import AppKit
import SwiftUI
import LockScreen

/// What the open windows are drawing.
@MainActor
private final class LockModel: ObservableObject {
    @Published var picture = LockPicture()
}

private struct LockSceneRoot: View {
    @ObservedObject var model: LockModel
    let size: CGSize

    var body: some View { LockScene(picture: model.picture, size: size) }
}

private struct LockControlsRoot: View {
    @ObservedObject var model: LockModel
    let music: any LockMusic
    let screen: CGSize

    var body: some View {
        if let track = model.picture.track {
            LockControls(picture: model.picture, screen: screen, track: track, playPause: music.playPause, next: music.next, previous: music.previous)
        }
    }
}

/// Shows the windows when the Mac locks, and removes them when it unlocks.
@MainActor
final class LockController: NSObject {
    private struct Panels {
        let screenFrame: NSRect
        let scene: LockPanel
        var controls: LockPanel?
    }

    private let store: UserDefaults
    private let music: any LockMusic
    private let model = LockModel()
    private lazy var skyLight = SkyLight()
    private var machine = LockMachine()
    private var panels: Panels?
    private var timer: Timer?
    private var wallpaperTask: Task<Void, Never>?
    private var isDisplayAsleep = false

    init(store: UserDefaults, music: any LockMusic) {
        self.store = store
        self.music = music
        super.init()
        music.onChange = { [weak self] in self?.musicChanged() }

        // macOS holds these back from an app that is not active, unless asked to deliver at once.
        let lock = DistributedNotificationCenter.default()
        lock.addObserver(self, selector: #selector(screenLocked), name: .init("com.apple.screenIsLocked"),
                         object: nil, suspensionBehavior: .deliverImmediately)
        lock.addObserver(self, selector: #selector(screenUnlocked), name: .init("com.apple.screenIsUnlocked"),
                         object: nil, suspensionBehavior: .deliverImmediately)

        let workspace = NSWorkspace.shared.notificationCenter
        workspace.addObserver(self, selector: #selector(displaySlept),
                              name: NSWorkspace.screensDidSleepNotification, object: nil)
        workspace.addObserver(self, selector: #selector(displayWoke),
                              name: NSWorkspace.screensDidWakeNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(screensChanged),
                                               name: NSApplication.didChangeScreenParametersNotification, object: nil)
    }

    // MARK: Events

    @objc private func screenLocked() {
        guard machine.phase == .hidden else { return }
        let settings = LockSettings.load(from: store)
        guard settings.isOn else { return }
        machine.locked(at: uptime)
        isDisplayAsleep = CGDisplayIsAsleep(CGMainDisplayID()) != 0
        model.picture = LockPicture(settings: settings, track: music.track, phase: machine.phase)
        update()
    }

    @objc private func screenUnlocked() {
        machine.unlocked()
        wallpaperTask?.cancel()
        wallpaperTask = nil
        model.picture.isLeaving = true
        dismissPanels()
    }

    @objc private func displaySlept() {
        isDisplayAsleep = true
        updateTimer()
    }

    @objc private func displayWoke() {
        isDisplayAsleep = false
        updateTimer()
    }

    @objc private func screensChanged() {
        guard let panels, panels.screenFrame != NSScreen.screens.first?.frame else { return }
        closePanels()
        update()
    }

    private func musicChanged() {
        guard machine.phase != .hidden else { return }
        model.picture.track = music.track
        update()
    }

    // MARK: Windows

    private func update() {
        loadWallpaperIfNeeded()
        updatePanels()
        updateTimer()
    }

    private func loadWallpaperIfNeeded() {
        let picture = model.picture
        // Asks what would appear if there were a wallpaper.
        let wanted = LockContent(picture.settings, hasMusic: picture.track != nil, hasWallpaper: true)
        guard wanted.background == .wallpaper, wallpaperTask == nil, let screen = NSScreen.screens.first else { return }
        wallpaperTask = Task { [weak self] in
            let wallpaper = await Wallpaper.load(for: screen)
            guard let self, !Task.isCancelled, let wallpaper else { return }
            self.model.picture.wallpaper = wallpaper
            self.updatePanels()
            self.updateTimer()
        }
    }

    private func updatePanels() {
        let content = model.picture.content
        guard machine.phase != .hidden, !content.isEmpty,
              let frame = NSScreen.screens.first?.frame, let skyLight else {
            closePanels()
            return
        }
        if panels == nil {
            let scene = LockPanel(frame: frame, takesClicks: false,
                                  content: LockSceneRoot(model: model, size: frame.size))
            show(scene, above: skyLight)
            panels = Panels(screenFrame: frame, scene: scene)
        }
        // While it covers the screen, the mouse stops here. A drag that reached the screen of
        // Apple underneath left squares and a second pointer on top of the picture.
        panels?.scene.ignoresMouseEvents = content.background == .none
        if !content.controls {
            panels?.controls?.close()
            panels?.controls = nil
        } else if panels?.controls == nil {
            // The layout counts from the top of the screen, and AppKit from the bottom.
            let place = LockLayout(width: frame.width, height: frame.height).controls
            let controls = LockPanel(frame: NSRect(x: frame.minX + place.minX, y: frame.maxY - place.maxY,
                                                   width: place.width, height: place.height),
                                     takesClicks: true, content: LockControlsRoot(model: model, music: music, screen: frame.size))
            // Always over the picture, even after a click on it.
            controls.level = NSWindow.Level(NSWindow.Level.screenSaver.rawValue + 1)
            show(controls, above: skyLight)
            panels?.controls = controls
        }
    }

    private func show(_ panel: LockPanel, above skyLight: SkyLight) {
        panel.alphaValue = 0
        panel.orderFrontRegardless()
        skyLight.raise(panel)
        NSAnimationContext.runAnimationGroup { context in
            context.duration = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? 0 : 0.5
            panel.animator().alphaValue = 1
        }
    }

    /// The screen of Apple takes a moment to leave after the unlock. The picture stays over it
    /// meanwhile and then fades, or it would be seen for an instant.
    private func dismissPanels() {
        let leaving = [panels?.scene, panels?.controls].compactMap { $0 }
        panels = nil
        updateTimer()
        // The person is already back: nothing here may take a click.
        for panel in leaving { panel.ignoresMouseEvents = true }
        Task { [weak self] in
            if !leaving.isEmpty {
                try? await Task.sleep(for: .seconds(0.4))
                let fade = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? 0 : 0.35
                await NSAnimationContext.runAnimationGroup { context in
                    context.duration = fade
                    for panel in leaving { panel.animator().alphaValue = 0 }
                }
                for panel in leaving { panel.close() }
            }
            // Lets go of the wallpaper, which is large, unless the Mac locked again.
            if let self, self.machine.phase == .hidden { self.model.picture = LockPicture() }
        }
    }

    private func closePanels() {
        panels?.scene.close()
        panels?.controls?.close()
        panels = nil
        updateTimer()
    }

    // MARK: Time

    private var uptime: Double { ProcessInfo.processInfo.systemUptime }

    /// Runs only while there is something on a screen that is awake.
    private func updateTimer() {
        guard panels != nil, !isDisplayAsleep else {
            timer?.invalidate()
            timer = nil
            return
        }
        guard timer == nil else { return }
        // Shorter than the pause that `LockMachine` takes for a touch, so none is missed.
        let timer = Timer(timeInterval: 0.2, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        timer.tolerance = 0.05
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        tick()
    }

    private func tick() {
        machine.tick(at: uptime, idle: Self.idle)
        // Each change draws the whole screen again, so only the real ones are published.
        if model.picture.phase != machine.phase { model.picture.phase = machine.phase }
        let now = Date()
        if !Calendar.current.isDate(now, equalTo: model.picture.now, toGranularity: .minute) {
            model.picture.now = now
        }
    }

    /// Seconds since the last touch on the keyboard, mouse or trackpad.
    private static var idle: Double {
        // `kCGAnyInputEventType`, which Swift does not import.
        guard let anyInput = CGEventType(rawValue: ~0) else { return .infinity }
        return CGEventSource.secondsSinceLastEventType(.hidSystemState, eventType: anyInput)
    }
}
