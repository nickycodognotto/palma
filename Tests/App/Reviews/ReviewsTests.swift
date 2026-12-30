import Foundation
import SwiftUI
import Testing
import DevKit
@testable import Palma

@MainActor private func makeContext() -> FeatureContext {
    let name = "palma-test-\(UUID().uuidString)"
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(name)
    return FeatureContext(folder: folder, store: UserDefaults(suiteName: name)!, uptime: { 0 }, home: folder)
}

private final class GitHub: @unchecked Sendable {
    private let lock = NSLock()
    private var stored: String?
    private var asked: [[String]] = []
    var answer: String? {
        get { lock.withLock { stored } }
        set { lock.withLock { stored = newValue } }
    }
    var calls: [[String]] { lock.withLock { asked } }
    func run(_ program: String, _ arguments: [String]) -> Data? {
        lock.withLock {
            asked.append([program] + arguments)
            return stored.map { Data($0.utf8) }
        }
    }
}

private func list(_ numbers: Int...) -> String {
    let items = numbers.map {
        #"{"number":\#($0),"title":"PR \#($0)","url":"https://github.com/ana/vitrine/pull/\#($0)","repository":{"name":"vitrine","nameWithOwner":"ana/vitrine"}}"#
    }
    return "[" + items.joined(separator: ",") + "]"
}

@MainActor private func makeModel(_ context: FeatureContext, _ gitHub: GitHub) -> (ReviewsModel, DevModel) {
    let dev = DevModel(context: context, run: { _, _, _ in nil })
    return (ReviewsModel(context: context, dev: dev, run: { program, arguments, _ in gitHub.run(program, arguments) }), dev)
}

@Test func readsTheRequests() throws {
    #expect(try ReviewRequest.parse(gh: Data(list(42).utf8))
            == [ReviewRequest(number: 42, title: "PR 42", url: "https://github.com/ana/vitrine/pull/42", project: "vitrine")])
    #expect(throws: (any Error).self) { try ReviewRequest.parse(gh: Data("erro".utf8)) }
}

@MainActor @Test func warnsAboutNewRequests() async {
    let context = makeContext(), gitHub = GitHub()
    var opened: [NotchTab] = []
    context.openTab = { opened.append($0) }
    let (model, dev) = makeModel(context, gitHub)
    gitHub.answer = list(41)
    await model.refresh()
    #expect(gitHub.calls.first?.prefix(3) == ["gh", "search", "prs"])
    #expect(gitHub.calls.first?.contains("--review-requested=@me") == true)
    #expect(model.requests.map(\.number) == [41])
    // The very first reading is silent.
    #expect(context.notices.current == nil)

    gitHub.answer = list(41, 42)
    await model.refresh()
    #expect(context.notices.current?.source == "github")
    #expect(context.notices.current?.title == "Pediram sua revisão")
    #expect(context.notices.current?.detail == "vitrine, PR 42")
    #expect(context.notices.current?.actions == ["Ver"])
    context.notices.act(0)
    #expect(opened == [.dev])
    #expect(dev.section == .github)

    await model.refresh()
    #expect(context.notices.current == nil)
}

@MainActor @Test func severalRequestsMakeOneNotice() async {
    let context = makeContext(), gitHub = GitHub()
    let (model, _) = makeModel(context, gitHub)
    gitHub.answer = "[]"
    await model.refresh()
    gitHub.answer = list(1, 2, 3)
    await model.refresh()
    #expect(context.notices.current?.title == "Pediram sua revisão em 3 PRs")
    #expect(context.notices.current?.detail == "vitrine, PR 1; vitrine, PR 2; vitrine, PR 3")
    context.notices.dismiss()
    #expect(context.notices.current == nil)
}

@MainActor @Test func remembersBetweenOpenings() async {
    let context = makeContext(), gitHub = GitHub()
    gitHub.answer = list(1)
    await makeModel(context, gitHub).0.refresh()
    let (reopened, _) = makeModel(context, gitHub)
    await reopened.refresh()
    #expect(context.notices.current == nil)
    gitHub.answer = list(1, 2)
    await makeModel(context, gitHub).0.refresh()
    #expect(context.notices.current?.detail == "vitrine, PR 2")
}

@MainActor @Test func aFailureForgetsNothing() async {
    let context = makeContext(), gitHub = GitHub()
    let (model, _) = makeModel(context, gitHub)
    gitHub.answer = list(1)
    await model.refresh()
    for failure in [nil, "sem rede"] as [String?] {
        gitHub.answer = failure
        await model.refresh()
        #expect(model.requests.map(\.number) == [1])
    }
    gitHub.answer = list(1)
    await model.refresh()
    #expect(context.notices.current == nil)
}

@MainActor @Test func theTabIsDrawn() throws {
    let features = Features(context: makeContext())
    features.dev.section = .github
    #expect(try !Renderer.png(DevTab(features: features).frame(width: 682, height: DevTab.height)).isEmpty)
}
