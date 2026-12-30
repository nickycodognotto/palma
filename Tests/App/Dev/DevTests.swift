import Foundation
import Testing
import DevKit
@testable import Palma

@MainActor private func makeContext() -> FeatureContext {
    let name = "palma-test-\(UUID().uuidString)"
    return FeatureContext(folder: FileManager.default.temporaryDirectory.appendingPathComponent(name),
                          store: UserDefaults(suiteName: name)!, uptime: { 0 })
}

/// Answers of the programs, by name. `nil` means the program could not run.
private final class Programs: @unchecked Sendable {
    private let lock = NSLock()
    private var answers: [String: String] = [:]
    func set(_ program: String, _ answer: String?) { lock.withLock { answers[program] = answer } }
    func run(_ program: String) -> Data? { lock.withLock { answers[program].map { Data($0.utf8) } } }
}

private let shop = URL(fileURLWithPath: "/projetos/vitrine", isDirectory: true)

@MainActor private func makeModel(_ context: FeatureContext, _ programs: Programs) -> DevModel {
    DevModel(context: context, run: { program, _, _ in programs.run(program) })
}

private func request(check: String, review: String = "") -> String {
    #"[{"number":42,"title":"Contato","url":"https://exemplo.dev/42","isDraft":false,"reviewDecision":"\#(review)","statusCheckRollup":[{"conclusion":"\#(check)","status":"COMPLETED"}]}]"#
}

@MainActor @Test func listsPortsAndProjects() async {
    let programs = Programs()
    programs.set("lsof", "p120\ncnode\nn*:3000\np90\ncpostgres\nn127.0.0.1:5432\n")
    programs.set("git", "# branch.oid abcdef1234567890\n# branch.head feat/contato\n1 .M N... 100644 100644 100644 a b x.txt\n? novo.txt\n")
    let model = makeModel(makeContext(), programs)
    await model.refreshPorts()
    #expect(model.ports.map(\.port) == [3000, 5432])
    #expect(model.ports.first?.process == "node")
    model.setFolders([shop])
    await model.refreshProjects()
    #expect(model.projects.count == 1)
    #expect(model.projects.first?.folder.lastPathComponent == "vitrine")
    #expect(model.projects.first?.status.branch == "feat/contato")
    #expect(model.projects.first?.status.changes == 2)
}

@MainActor @Test func warnsWhenAPullRequestChanges() async {
    let context = makeContext(), programs = Programs()
    var opened: [NotchTab] = []
    context.openTab = { opened.append($0) }
    let model = makeModel(context, programs)
    model.setFolders([shop])
    programs.set("gh", request(check: "SUCCESS"))
    await model.refreshRequests()
    #expect(model.requests.map(\.project) == ["vitrine"])
    #expect(context.notices.current == nil)

    programs.set("gh", request(check: "FAILURE"))
    await model.refreshRequests()
    #expect(model.requests.first?.pullRequest.state == .failing)
    #expect(context.notices.current?.source == "github")
    #expect(context.notices.current?.title == "Testes quebraram")
    #expect(context.notices.current?.detail == "vitrine, PR 42")
    context.notices.act(0)
    #expect(opened == [.dev])
    #expect(model.section == .github)

    programs.set("gh", nil)
    await model.refreshRequests()
    #expect(model.requests.count == 1)
    #expect(context.notices.current == nil)

    programs.set("gh", request(check: "SUCCESS", review: "APPROVED"))
    await model.refreshRequests()
    #expect(context.notices.current?.title == "Pronto para mesclar")
}

@MainActor @Test func firstReadingIsSilent() async {
    let context = makeContext(), programs = Programs()
    programs.set("gh", request(check: "FAILURE"))
    let model = makeModel(context, programs)
    model.setFolders([shop])
    await model.refreshRequests()
    #expect(model.requests.count == 1)
    #expect(context.notices.current == nil)
}

@MainActor @Test func choicesAreRemembered() {
    let context = makeContext()
    let model = makeModel(context, Programs())
    #expect(model.section == .ports)
    model.section = .converter
    model.setFolders([shop])
    let reopened = makeModel(context, Programs())
    #expect(reopened.section == .converter)
    #expect(reopened.folders.map(\.path) == ["/projetos/vitrine"])
}

@MainActor @Test func converts() {
    let model = makeModel(makeContext(), Programs())
    #expect(model.input.isEmpty)
    model.input = #"{"b":1}"#
    model.convert(.json)
    #expect(model.output == "{\n  \"b\": 1\n}")
    model.input = "Palma"
    model.convert(.base64)
    #expect(model.output == "UGFsbWE=")
    model.convert(.json)
    #expect(model.output == "Isso não é um JSON válido.")
    model.convert(.color)
    #expect(model.output == "Escreva uma cor como #ff9a76.")
    model.convert(.date)
    #expect(model.output == "Escreva uma data ou um número de segundos.")
    model.convert(.uuid)
    #expect(UUID(uuidString: model.output) != nil)
    model.input = "#ff9a76"
    model.convert(.color)
    #expect(model.output == "rgb(255, 154, 118)")
}
