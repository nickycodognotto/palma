import AppKit
import SwiftUI
import Testing
@testable import Palma

private final class Answer: @unchecked Sendable {
    var tag: String?
    var asset = "Palma.dmg"
    var count = 0
    init(_ tag: String?) { self.tag = tag }
    func data() throws -> Data {
        count += 1
        guard let tag else { throw URLError(.notConnectedToInternet) }
        return Data(#"{"tag_name":"\#(tag)","assets":[{"name":"\#(asset)"}]}"#.utf8)
    }
}

@MainActor private func make(_ answer: Answer, version: String? = "0.1.9") -> UpdatesModel {
    let name = "palma-test-\(UUID().uuidString)"
    let context = FeatureContext(folder: FileManager.default.temporaryDirectory.appendingPathComponent(name),
                                 store: UserDefaults(suiteName: name)!, uptime: { 0 })
    return UpdatesModel(context: context, version: version) { try answer.data() }
}

@MainActor @Test func comparesTheNumbers() async {
    for (tag, status) in [("v0.1.10", UpdatesModel.Status.available("0.1.10")), ("v0.2.0", .available("0.2.0")),
                          ("v0.1.9", .current), ("v0.1.8", .current), ("beta", .failed)] {
        let model = make(Answer(tag))
        await model.check()
        #expect(model.status == status, "\(tag)")
    }
}

@MainActor @Test func waitsForTheInstaller() async {
    let answer = Answer("v0.2.0")
    answer.asset = "SHA256SUMS.txt"
    let model = make(answer)
    await model.check()
    #expect(model.status == .current)
}

@MainActor @Test func asksOnlyWhenItShould() async {
    let answer = Answer("v0.2.0"), model = make(answer)
    #expect(answer.count == 0)
    model.setAutomatic(false)
    await model.settingsOpened()
    #expect(answer.count == 0)
    model.setAutomatic(true)
    await model.settingsOpened()
    await model.settingsOpened()
    #expect(answer.count == 1)
    await model.check()
    #expect(answer.count == 2)
    let development = Answer("v0.2.0"), outside = make(development, version: nil)
    await outside.check()
    #expect(development.count == 0)
}

@MainActor @Test func aFailureKeepsWhatWasFound() async {
    let answer = Answer(nil), model = make(answer)
    await model.settingsOpened()
    #expect(model.status == .failed)
    answer.tag = "v0.2.0"
    await model.settingsOpened()
    #expect(model.status == .available("0.2.0"))
    answer.tag = nil
    await model.check()
    #expect(model.status == .available("0.2.0"))
}
