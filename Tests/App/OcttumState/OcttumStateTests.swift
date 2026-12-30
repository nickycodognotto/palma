import Foundation
import Testing
import AgentLink
import LocalLink
@testable import Palma

@MainActor private func makeModel() -> (AgentsModel, FeatureContext) {
    let name = "palma-test-\(UUID().uuidString)"
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(name)
    let context = FeatureContext(folder: folder, store: UserDefaults(suiteName: name)!, uptime: { 0 }, home: folder)
    return (AgentsModel(context: context, claudeSettings: folder.appendingPathComponent("settings.json"), hookCommand: "x"), context)
}

private func octtum(_ title: String, _ project: String, _ state: String? = nil) throws -> Command {
    try Command.parse(["notify", title, "--source", "octtum", "--detail", project] + (state.map { ["--state", $0] } ?? []))
}

@Test func readsTheState() throws {
    #expect(try octtum("Aba Som", "palma", "working")
            == .agent(source: "octtum", state: "working", project: "palma", message: "Aba Som"))
    #expect(try Command.parse(["notify", "Posso?", "--state", "waiting", "--source", "octtum"])
            == .agent(source: "octtum", state: "waiting", project: "", message: "Posso?"))
    // Finished is what the command already did.
    #expect(try octtum("Pronto", "palma", "finished") == .notify(title: "Pronto", detail: "palma", source: "octtum"))
    #expect(try octtum("Pronto", "palma") == .notify(title: "Pronto", detail: "palma", source: "octtum"))
}

@Test func refusesOtherStates() {
    for bad in [["notify", "a", "--source", "octtum", "--state", "dormindo"], ["notify", "a", "--source", "octtum", "--state"],
                ["notify", "a", "--state", "working"], ["notify", "a", "--source", "build", "--state", "waiting"]] {
        #expect(throws: (any Error).self) { try Command.parse(bad) }
    }
}

@MainActor @Test func followsAPlanFromStartToEnd() throws {
    let (model, context) = makeModel()
    var working: [Bool] = []
    model.onWorkingChange = { working.append($0) }
    model.receive(try octtum("Aba Som", "palma", "working"))
    #expect(model.sessions == [AgentEvent(source: .octtum, session: "palma", project: "palma", state: .working, message: "Aba Som")])
    #expect(model.isWorking)
    #expect(context.notices.current == nil)

    model.receive(try octtum("Aprovar o plano?", "palma", "waiting"))
    #expect(model.sessions.map(\.state) == [.waiting])
    #expect(context.notices.current?.source == "octtum")
    #expect(context.notices.current?.title == "Octtum precisa de você")
    #expect(context.notices.current?.detail == "palma: Aprovar o plano?")
    #expect(context.notices.current?.waitsForAnswer == true)

    model.receive(try octtum("Aba Som", "palma", "working"))
    #expect(context.notices.current == nil)

    model.receive(try octtum("3 de 3 tarefas aprovadas", "palma"))
    #expect(model.sessions.map(\.state) == [.finished])
    #expect(context.notices.current?.title == "3 de 3 tarefas aprovadas")
    #expect(working == [true, false, true, false])
}

@MainActor @Test func finishingAnswersTheOldQuestion() throws {
    let (model, context) = makeModel()
    model.receive(try octtum("Posso?", "palma", "waiting"))
    model.receive(try octtum("Pronto", "palma"))
    #expect(context.notices.current?.title == "Pronto")
    context.notices.dismiss()
    #expect(context.notices.current == nil)
}

@MainActor @Test func projectsDoNotMix() throws {
    let (model, _) = makeModel()
    model.receive(try octtum("a", "palma", "working"))
    model.receive(try octtum("b", "vitrine", "working"))
    model.receive(try octtum("Pronto", "palma"))
    #expect(model.sessions.map(\.project) == ["vitrine", "palma"])
    #expect(model.isWorking)
}
