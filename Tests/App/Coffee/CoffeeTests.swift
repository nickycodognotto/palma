import Foundation
import SwiftUI
import Testing
import Power
@testable import Palma

@MainActor private func makeContext() -> FeatureContext {
    let name = "palma-test-\(UUID().uuidString)"
    let context = FeatureContext(folder: FileManager.default.temporaryDirectory.appendingPathComponent(name),
                                 store: UserDefaults(suiteName: name)!, uptime: { 0 })
    context.now = { Date(timeIntervalSince1970: 1_000_000) }
    return context
}

@MainActor private final class Runs {
    var arguments: [[String]] = []
    var running = 0
    func launch(_ arguments: [String]) -> () -> Void {
        self.arguments.append(arguments)
        running += 1
        return { self.running -= 1 }
    }
}

@MainActor private func makeModel(_ context: FeatureContext, _ runs: Runs) -> CoffeeModel {
    CoffeeModel(context: context, launch: { runs.launch($0) })
}

@MainActor @Test func keepsTheMacAwake() {
    let context = makeContext(), runs = Runs()
    let model = makeModel(context, runs)
    #expect(model.statusText == "O Mac dorme normalmente")
    #expect(model.remainingLabel == "")
    model.choose(.h1)
    #expect(model.choice == .h1)
    #expect(runs.arguments.last?.contains("3600") == true)
    #expect(runs.arguments.last?.contains("-w") == true)
    #expect(model.remainingLabel == "1h00")
    context.now = { Date(timeIntervalSince1970: 1_000_000 + 90) }
    #expect(model.remainingLabel == "59 min")
    #expect(model.statusText == "Acordado por mais 59 min")
    model.choose(.noLimit)
    #expect(runs.running == 1)
    #expect(model.remainingLabel == "∞")
    #expect(model.statusText == "Acordado sem limite")
    model.turnOff()
    #expect(runs.running == 0)
    #expect(model.choice == nil)
    #expect(context.notices.current == nil)
}

@MainActor @Test func warnsWhenItEnds() {
    let context = makeContext(), runs = Runs()
    let model = makeModel(context, runs)
    model.choose(.m15)
    model.check()
    #expect(model.choice == .m15)
    context.now = { Date(timeIntervalSince1970: 1_000_000 + 900) }
    model.check()
    #expect(model.choice == nil)
    #expect(runs.running == 0)
    #expect(context.notices.current?.source == "coffee")
    #expect(context.notices.current?.title == "O café acabou")
    #expect(context.notices.current?.actions == ["+1 hora", "Ok"])
    context.notices.act(0)
    #expect(model.choice == .h1)
    #expect(runs.running == 1)
}

@MainActor @Test func lastsUntilTheAgentsFinish() {
    let context = makeContext(), runs = Runs()
    let model = makeModel(context, runs)
    model.choose(.untilAgentsFinish)
    #expect(model.choice == nil)
    #expect(runs.running == 0)
    model.agentsWorkingChanged(true)
    model.choose(.untilAgentsFinish)
    #expect(runs.running == 1)
    #expect(model.remainingLabel == "agentes")
    model.agentsWorkingChanged(false)
    #expect(model.choice == nil)
    #expect(runs.running == 0)
    #expect(context.notices.current?.title == "O café acabou")
}

@MainActor @Test func screenChoiceIsRememberedAndAppliesNow() {
    let context = makeContext(), runs = Runs()
    let model = makeModel(context, runs)
    #expect(model.displayMaySleep)
    model.choose(.m30)
    #expect(runs.arguments.last?.contains("-d") == false)
    context.now = { Date(timeIntervalSince1970: 1_000_000 + 600) }
    model.setDisplayMaySleep(false)
    #expect(runs.running == 1)
    #expect(runs.arguments.last?.contains("-d") == true)
    #expect(runs.arguments.last?.contains("1200") == true)
    #expect(!makeModel(context, Runs()).displayMaySleep)
}

@MainActor @Test func tabFollowsTheCoffee() throws {
    func picture(_ choice: Coffee.Choice?) throws -> Data {
        let features = Features(context: makeContext())
        if let choice { features.coffee.choose(choice) }
        defer { features.coffee.turnOff() }
        return try Renderer.png(CoffeeTab(features: features).frame(width: 682, height: CoffeeTab.height))
    }
    #expect(try picture(nil) != picture(.noLimit))
}
