import AppKit
import Notices

/// How much a notice adds below the closed notch, and the sizes `NoticeView` draws with.
@MainActor
enum NoticeLayout {
    /// A title and a detail of one line each.
    static let minHeight = 44.0
    /// From here on the text scrolls.
    static let maxHeight = 200.0
    /// The narrowest the notice gets.
    static let minWidth = 360.0

    static let sidePadding = 12.0
    static let topPadding = 3.0
    static let bottomPadding = 9.0
    static let markSize = 26.0
    static let spacing = 10.0
    static let buttonPadding = 11.0
    static let buttonSpacing = 6.0

    static let titleFont = NSFont.systemFont(ofSize: 13, weight: .semibold)
    static let detailFont = NSFont.systemFont(ofSize: 13)
    static let buttonFont = NSFont.systemFont(ofSize: 13, weight: .semibold)

    static func height(of notice: Notice?) -> Double {
        guard let notice else { return minHeight }
        let needed = textHeight(of: notice) + topPadding + bottomPadding
        return min(max(needed, minHeight), maxHeight)
    }

    /// True when the text does not fit even in the tallest notice.
    static func scrolls(_ notice: Notice) -> Bool {
        textHeight(of: notice) + topPadding + bottomPadding > maxHeight
    }

    /// Title and detail, wrapped in what the mark and the buttons leave of the narrowest notice.
    private static func textHeight(of notice: Notice) -> Double {
        var width = minWidth - 2 * sidePadding - markSize - spacing
        if !notice.actions.isEmpty {
            let buttons: [Double] = notice.actions.map { action in
                let label = (action as NSString).size(withAttributes: [.font: buttonFont])
                return ceil(Double(label.width)) + 2 * buttonPadding
            }
            width -= spacing + buttons.reduce(0, +) + buttonSpacing * Double(buttons.count - 1)
        }
        // A little narrower, so a line measured as just fitting is never one line short on screen.
        width = max(width - 2, 60)
        return height(of: notice.title, font: titleFont, width: width)
            + height(of: notice.detail, font: detailFont, width: width)
    }

    private static func height(of text: String, font: NSFont, width: Double) -> Double {
        guard !text.isEmpty else { return 0 }
        func measure(_ text: String) -> Double {
            (text as NSString).boundingRect(with: NSSize(width: width, height: .greatestFiniteMagnitude),
                                            options: [.usesLineFragmentOrigin, .usesFontLeading],
                                            attributes: [.font: font]).height
        }
        // SwiftUI gives each line a whole number of points.
        let lines = (measure(text) / measure("A")).rounded()
        return lines * ceil(measure("A"))
    }
}
