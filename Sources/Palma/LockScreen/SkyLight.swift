import AppKit

/// The private part of macOS that puts a window above the lock screen.
///
/// Nil when anything is missing, which may happen after an update of macOS.
@MainActor
final class SkyLight {
    private typealias MainConnection = @convention(c) () -> Int32
    private typealias CreateSpace = @convention(c) (Int32, Int32, Int32) -> Int32
    private typealias SetLevel = @convention(c) (Int32, Int32, Int32) -> Int32
    private typealias ShowSpaces = @convention(c) (Int32, CFArray) -> Int32
    private typealias AddWindows = @convention(c) (Int32, Int32, CFArray, Int32) -> Int32

    private static let path = "/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight"
    /// Above the lock screen.
    private static let level: Int32 = 400
    /// Takes the window out of every kind of space it was in.
    private static let allSpaces: Int32 = 7

    private let connection: Int32
    private let space: Int32
    private let addWindows: AddWindows

    init?() {
        guard let library = dlopen(Self.path, RTLD_NOW) else { return nil }
        func symbol<T>(_ name: String, as type: T.Type) -> T? {
            dlsym(library, name).map { unsafeBitCast($0, to: type) }
        }
        guard let mainConnection = symbol("SLSMainConnectionID", as: MainConnection.self),
              let createSpace = symbol("SLSSpaceCreate", as: CreateSpace.self),
              let setLevel = symbol("SLSSpaceSetAbsoluteLevel", as: SetLevel.self),
              let showSpaces = symbol("SLSShowSpaces", as: ShowSpaces.self),
              let addWindows = symbol("SLSSpaceAddWindowsAndRemoveFromSpaces", as: AddWindows.self)
        else { return nil }

        connection = mainConnection()
        guard connection != 0 else { return nil }
        space = createSpace(connection, 1, 0)
        guard space != 0 else { return nil }
        self.addWindows = addWindows
        // The results of these calls are not documented. If one fails, the windows
        // stay below the lock screen, and the person sees the one of Apple.
        _ = setLevel(connection, space, Self.level)
        _ = showSpaces(connection, [space] as CFArray)
    }

    /// The window must already be ordered in.
    func raise(_ window: NSWindow) {
        _ = addWindows(connection, space, [window.windowNumber] as CFArray, Self.allSpaces)
    }
}
