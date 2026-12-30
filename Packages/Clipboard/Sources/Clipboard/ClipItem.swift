import Foundation

public enum ClipContent: Equatable, Codable, Sendable {
    case text(String)
    case image(Data)
}

public struct ClipItem: Identifiable, Equatable, Codable, Sendable {
    public let id: UUID
    public let content: ClipContent
    public var pinned: Bool

    public init(id: UUID = UUID(), content: ClipContent, pinned: Bool = false) {
        self.id = id
        self.content = content
        self.pinned = pinned
    }
}
