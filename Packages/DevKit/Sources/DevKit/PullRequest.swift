import Foundation

public struct PullRequest: Equatable, Sendable {
    public enum State: Equatable, Sendable {
        case failing, ready, running, waiting, draft
    }

    public var number: Int
    public var title: String
    public var url: String
    public var state: State

    public init(number: Int, title: String, url: String, state: State) {
        self.number = number
        self.title = title
        self.url = url
        self.state = state
    }

    /// Reads the output of `gh pr list --json number,title,url,isDraft,reviewDecision,statusCheckRollup`.
    public static func parse(gh: Data) throws -> [PullRequest] {
        try JSONDecoder().decode([Entry].self, from: gh).map {
            PullRequest(number: $0.number, title: $0.title, url: $0.url, state: $0.state)
        }
    }

    /// Requests already known that have just become failing or ready.
    public static func news(from old: [PullRequest], to new: [PullRequest]) -> [PullRequest] {
        // The URL is the identity: numbers repeat across repositories.
        let known = Dictionary(old.map { ($0.url, $0.state) }, uniquingKeysWith: { first, _ in first })
        return new.filter { request in
            guard let previous = known[request.url], previous != request.state else { return false }
            return request.state == .failing || request.state == .ready
        }
    }

    private struct Entry: Decodable {
        /// A check run has `conclusion`; a commit status has `state`.
        struct Check: Decodable {
            var conclusion: String?
            var state: String?

            private var result: String {
                if let conclusion, !conclusion.isEmpty { return conclusion }
                return state ?? ""
            }

            var failed: Bool { ["FAILURE", "ERROR", "TIMED_OUT"].contains(result) }
            var running: Bool { ["", "PENDING", "EXPECTED"].contains(result) }
        }

        var number: Int
        var title: String
        var url: String
        var isDraft: Bool
        var reviewDecision: String?
        var statusCheckRollup: [Check]?

        var state: State {
            let checks = statusCheckRollup ?? []
            if checks.contains(where: \.failed) { return .failing }
            if isDraft { return .draft }
            if checks.contains(where: \.running) { return .running }
            return reviewDecision == "APPROVED" ? .ready : .waiting
        }
    }
}
