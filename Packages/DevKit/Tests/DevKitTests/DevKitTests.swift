import Foundation
import Testing
@testable import DevKit

@Test func formatsJSON() throws { #expect(try Converter.json(#"{"b":[1,2],"a":"é/"}"#) == "{\n  \"b\": [\n    1,\n    2\n  ],\n  \"a\": \"é/\"\n}") }
@Test func keepsLongNumbersAndEmptyLists() throws { #expect(try Converter.json(#"{"id":12345678901234567890,"n":1.10,"l":[],"o":{}}"#) == "{\n  \"id\": 12345678901234567890,\n  \"n\": 1.10,\n  \"l\": [],\n  \"o\": {}\n}") }
@Test func refusesBadJSON() { for bad in ["", "{a:1}", "{\"a\":1", "[1,]"] { #expect(throws: (any Error).self, "\(bad)") { try Converter.json(bad) } } }
@Test func base64BothWays() { #expect(Converter.base64("olá") == "b2zDoQ=="); #expect(Converter.base64("b2zDoQ==") == "olá"); #expect(Converter.base64("abcd") == "YWJjZA==") }
@Test func readsColors() throws { #expect(try Converter.color("#FF9A76") == "rgb(255, 154, 118)"); #expect(try Converter.color("fff") == "rgb(255, 255, 255)"); #expect(try Converter.color("rgb(255, 154, 118)") == "#FF9A76"); for bad in ["#12", "rgb(300,0,0)", "azul"] { #expect(throws: (any Error).self) { try Converter.color(bad) } } }
@Test func readsDates() throws { let u = TimeZone(identifier: "UTC")!; #expect(try Converter.date("1700000000", zone: u) == "2023-11-14T22:13:20Z"); #expect(try Converter.date("1700000000000", zone: u) == "2023-11-14T22:13:20Z"); #expect(try Converter.date("2023-11-14T22:13:20Z", zone: u) == "1700000000"); #expect(throws: (any Error).self) { try Converter.date("ontem", zone: u) } }
@Test func readsPorts() {
    let out = "p501\ncnode\nf23\nn*:3000\nf24\nn[::1]:3000\np77\ncpostgres\nf5\nn127.0.0.1:5432\n"
    #expect(PortList.parse(lsof: out) == [OpenPort(port: 3000, pid: 501, process: "node"), OpenPort(port: 5432, pid: 77, process: "postgres")]); #expect(PortList.parse(lsof: "").isEmpty)
}
@Test func readsGitStatus() {
    #expect(ProjectStatus.parse("# branch.oid abc\n# branch.head main\n# branch.ab +2 -1\n1 .M N... 100644 100644 100644 a b f.swift\n? novo.txt\n") == ProjectStatus(branch: "main", changes: 2, ahead: 2, behind: 1))
    #expect(ProjectStatus.parse("# branch.oid abc\n# branch.head (detached)\n") == ProjectStatus(branch: "abc", changes: 0, ahead: 0, behind: 0))
}
@Test func readsPullRequests() throws {
    let json = #"[{"number":7,"title":"A","url":"u7","isDraft":false,"reviewDecision":"","statusCheckRollup":[{"conclusion":"SUCCESS"},{"conclusion":"FAILURE"}]},{"number":8,"title":"B","url":"u8","isDraft":false,"reviewDecision":"APPROVED","statusCheckRollup":[{"conclusion":"SUCCESS"}]},{"number":9,"title":"C","url":"u9","isDraft":false,"reviewDecision":"REVIEW_REQUIRED","statusCheckRollup":[{"conclusion":"","status":"IN_PROGRESS"}]},{"number":10,"title":"D","url":"u10","isDraft":true,"reviewDecision":"","statusCheckRollup":[]}]"#
    #expect(try PullRequest.parse(gh: Data(json.utf8)).map(\.state) == [.failing, .ready, .running, .draft])
}
@Test func warnsOnlyOnChange() {
    let pr = { (s: PullRequest.State) in PullRequest(number: 7, title: "A", url: "u", state: s) }
    #expect(PullRequest.news(from: [pr(.running)], to: [pr(.failing)]) == [pr(.failing)]); #expect(PullRequest.news(from: [pr(.failing)], to: [pr(.failing)]).isEmpty); #expect(PullRequest.news(from: [pr(.failing)], to: [pr(.running)]).isEmpty)
}
