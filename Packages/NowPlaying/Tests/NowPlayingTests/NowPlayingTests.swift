import Foundation
import Testing
@testable import NowPlaying

private let first = #"{"type":"data","diff":false,"payload":{"title":"Aquarela","artist":"Toquinho","album":"A","playing":true,"duration":200,"elapsedTime":10,"timestamp":"2026-12-27T12:00:00Z","bundleIdentifier":"com.spotify.client","artworkData":"AQI="}}"#
private let start = ISO8601DateFormatter().date(from: "2026-12-27T12:00:00Z")!
private func reader(_ lines: String...) -> TrackReader { var r = TrackReader(); for l in lines { r.read(line: l) }; return r }
@Test func readsTrack() { let t = reader(first).track; #expect(t?.title == "Aquarela" && t?.artist == "Toquinho" && t?.isPlaying == true && t?.app == "com.spotify.client" && t?.artwork == Data([1, 2])) }
@Test func timeRunsWhilePlaying() { let t = reader(first).track!; #expect(t.elapsed(at: start + 5) == 15); #expect(t.elapsed(at: start + 999) == 200) }
@Test func diffChangesOnlyWhatCame() { let t = reader(first, #"{"type":"data","diff":true,"payload":{"playing":false,"elapsedTime":30,"artworkData":null}}"#).track!; #expect(t.title == "Aquarela" && !t.isPlaying && t.artwork == nil); #expect(t.elapsed(at: start + 50) == 30) }
@Test func keepsLastTrackWhenPlayerCloses() { let t = reader(first, #"{"type":"data","diff":false,"payload":{}}"#).track; #expect(t?.title == "Aquarela" && t?.isPlaying == false) }
@Test func garbageIsIgnored() { #expect(reader("", "oops", "{}").track == nil); #expect(reader(first, "oops").track?.title == "Aquarela") }
@Test func missingFieldsAreFine() { let t = reader(#"{"type":"data","diff":false,"payload":{"title":"Ao vivo","playing":true}}"#).track; #expect(t?.artist == "" && t?.duration == nil && t?.elapsed(at: start) == 0) }
