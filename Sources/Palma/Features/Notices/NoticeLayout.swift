import Notices

/// How much a notice adds below the closed notch.
@MainActor
enum NoticeLayout {
    static func height(of notice: Notice?) -> Double {
        44
    }
}
