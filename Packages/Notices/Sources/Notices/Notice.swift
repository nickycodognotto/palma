/// One line of information shown in the notch.
public struct Notice: Identifiable, Equatable, Sendable {
    public var id: String
    public var source: String
    public var title: String
    public var detail: String
    public var actions: [String]
    /// Stays on screen until dismissed.
    public var waitsForAnswer: Bool
    /// Notices with the same group become one.
    public var group: String?
    /// How many notices this one stands for.
    public var count: Int

    public init(id: String, source: String, title: String, detail: String,
                actions: [String] = [], waitsForAnswer: Bool = false, group: String? = nil) {
        self.id = id
        self.source = source
        self.title = title
        self.detail = detail
        self.actions = actions
        self.waitsForAnswer = waitsForAnswer
        self.group = group
        self.count = 1
    }
}
