import SwiftUI
import Notices

/// The current notice: mark of the source, title, detail and buttons side by side.
///
/// It fills the whole shape of the notch. The top belongs to the closed notch,
/// so the content stays at the bottom, `NoticeLayout.height(of:)` tall.
struct NoticeView: View {
    @ObservedObject var center: NoticeCenter

    var body: some View {
        if let notice = center.current {
            let source = NoticeSource(notice.source)
            let key = [notice.id, notice.title, notice.detail].joined(separator: "\n")
            row(notice, source)
                .padding(.horizontal, NoticeLayout.sidePadding)
                .padding(.top, NoticeLayout.topPadding)
                .padding(.bottom, NoticeLayout.bottomPadding)
                .frame(height: NoticeLayout.height(of: notice))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                .foregroundStyle(.white)
                .overlay { NoticeOutline(color: source.color, key: key) }
                .onChange(of: key, initial: true) {
                    let words: String = "\(notice.title). \(notice.detail)"
                    AccessibilityNotification.Announcement(words).post()
                }
        }
    }

    private func row(_ notice: Notice, _ source: NoticeSource) -> some View {
        HStack(spacing: NoticeLayout.spacing) {
            SourceMark(source: source, size: NoticeLayout.markSize)
                .overlay(alignment: .topTrailing) {
                    if notice.count > 1 { badge(notice.count) }
                }
            if NoticeLayout.scrolls(notice) {
                ScrollView { text(notice) }
                    // Another notice starts from the top.
                    .id(notice.id)
            } else {
                text(notice)
            }
            if !notice.actions.isEmpty { buttons(notice.actions, color: source.color) }
        }
    }

    private func text(_ notice: Notice) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(verbatim: notice.title)
                .font(Font(NoticeLayout.titleFont as CTFont))
                .fixedSize(horizontal: false, vertical: true)
            if !notice.detail.isEmpty {
                Text(verbatim: notice.detail)
                    .font(Font(NoticeLayout.detailFont as CTFont))
                    .foregroundStyle(Palette.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func buttons(_ actions: [String], color: Color) -> some View {
        HStack(spacing: NoticeLayout.buttonSpacing) {
            ForEach(Array(actions.enumerated()), id: \.offset) { index, action in
                Button {
                    center.act(index)
                } label: {
                    Text(verbatim: action)
                        .font(Font(NoticeLayout.buttonFont as CTFont))
                        .foregroundStyle(index == 0 ? Color.black : Color.white)
                        .padding(.horizontal, NoticeLayout.buttonPadding)
                        .frame(minHeight: 28)
                        .background(index == 0 ? color : Color.white.opacity(0.14),
                                    in: RoundedRectangle(cornerRadius: 10))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .fixedSize()
    }

    private func badge(_ count: Int) -> some View {
        Text(verbatim: "\(count)")
            .font(.system(size: 9, weight: .bold))
            .monospacedDigit()
            .foregroundStyle(.black)
            .padding(.horizontal, 4)
            .frame(minWidth: 14, minHeight: 14)
            .background(.white, in: Capsule())
            .fixedSize()
            .offset(x: 6, y: -5)
            .accessibilityLabel("\(count) avisos")
    }
}
