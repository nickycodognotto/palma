/// What appears on the lock screen.
public struct LockContent: Equatable, Sendable {
    public enum Background: Sendable { case none, wallpaper, cover }

    public var background: Background
    public var clock: Bool
    public var date: Bool
    public var cover: Bool
    public var controls: Bool

    public init(background: Background, clock: Bool, date: Bool, cover: Bool, controls: Bool) {
        self.background = background
        self.clock = clock
        self.date = date
        self.cover = cover
        self.controls = controls
    }

    public init(_ settings: LockSettings, hasMusic: Bool, hasWallpaper: Bool) {
        guard settings.isOn else {
            self.init(background: .none, clock: false, date: false, cover: false, controls: false)
            return
        }
        let background: Background
        if hasMusic && settings.showsBackground {
            background = .cover
        } else if hasWallpaper && (settings.showsClock || settings.showsDate) {
            background = .wallpaper
        } else {
            background = .none
        }
        // The background is what covers Apple's clock: without it there would be two.
        let coversSystemClock = background != .none
        self.init(
            background: background,
            clock: settings.showsClock && coversSystemClock,
            date: settings.showsDate && coversSystemClock,
            cover: settings.showsCover && hasMusic,
            controls: settings.showsControls && hasMusic
        )
    }

    /// The battery of Apple is only hidden when something covers the screen.
    public func showsBattery(_ settings: LockSettings) -> Bool {
        settings.isOn && settings.showsBattery && background != .none
    }

    public var isEmpty: Bool {
        background == .none && !clock && !date && !cover && !controls
    }
}
