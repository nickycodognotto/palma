import Combine
import SwiftUI
import Notices

/// Says each notice to VoiceOver once, however many screens draw it.
///
/// There is one for each `NoticeCenter`. It follows the center and not a view,
/// so it also sees the notice leave, and an equal one later is said again.
@MainActor
final class NoticeAnnouncer {
    private static let announcers = NSMapTable<NoticeCenter, NoticeAnnouncer>.weakToStrongObjects()

    private var subscription: AnyCancellable?

    /// Every view of a notice calls it. Only the first call of a center does something.
    static func follow(_ center: NoticeCenter) {
        guard announcers.object(forKey: center) == nil else { return }
        announcers.setObject(NoticeAnnouncer(center), forKey: center)
    }

    private init(_ center: NoticeCenter) {
        // The notice on screen now comes right away. The id tells apart two notices with the same words,
        // and no notice is an empty key, which is not said.
        subscription = center.$current
            .map { notice in notice.map { [$0.id, $0.title, $0.detail] } ?? [] }
            .removeDuplicates()
            .filter { !$0.isEmpty }
            .sink { key in
                let words: String = "\(key[1]). \(key[2])"
                AccessibilityNotification.Announcement(words).post()
            }
    }
}
