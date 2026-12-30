import Foundation

/// A pull request that asks for the review of the person.
public struct ReviewRequest: Equatable, Sendable {
    public var number: Int
    public var title: String
    public var url: String
    /// The name of the repository.
    public var project: String

    public init(number: Int, title: String, url: String, project: String) {
        self.number = number
        self.title = title
        self.url = url
        self.project = project
    }

    /// Reads the output of `gh search prs --json number,title,url,repository`.
    public static func parse(gh: Data) throws -> [ReviewRequest] {
        try JSONDecoder().decode([Entry].self, from: gh).map {
            ReviewRequest(number: $0.number, title: $0.title, url: $0.url, project: $0.repository.name)
        }
    }

    private struct Entry: Decodable {
        struct Repository: Decodable {
            var name: String
        }

        var number: Int
        var title: String
        var url: String
        var repository: Repository
    }
}
