import SwiftUI

/// A spring described by the values SwiftUI takes.
public struct Spring: Equatable, Sendable {
    public var response: Double
    public var damping: Double

    public init(response: Double, damping: Double) {
        self.response = response
        self.damping = damping
    }

    /// Nil when "Reduce motion" is on, so the change happens without animation.
    public func animation(reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : .spring(response: response, dampingFraction: damping)
    }
}

/// The approved animations.
public enum Motion {
    public static let open = Spring(response: 0.25, damping: 1.00)
    public static let close = Spring(response: 0.20, damping: 1.00)
    public static let notice = Spring(response: 0.58, damping: 0.68)
    public static let tab = Spring(response: 0.42, damping: 1.00)
}
