import Testing
@testable import NowPlaying

@Test func onlyMusicPlayersCount() {
    #expect(MusicApps.isMusic("com.spotify.client", isInstalled: true, category: nil))
    #expect(MusicApps.isMusic("com.exemplo.player", isInstalled: true, category: "public.app-category.music"))
    #expect(!MusicApps.isMusic("net.whatsapp.WhatsApp", isInstalled: true, category: "public.app-category.social-networking"))
    #expect(!MusicApps.isMusic("com.google.Chrome", isInstalled: true, category: nil))
    #expect(MusicApps.isMusic("com.exemplo.player", isInstalled: false, category: nil))
}

/// Safari plays through a helper: the app that counts is the one that owns it.
@Test func theOwnerOfAHelperIsTheApp() {
    var reader = TrackReader()
    reader.read(line: #"{"type":"data","diff":false,"payload":{"title":"Vídeo","playing":true,"bundleIdentifier":"com.apple.WebKit.GPU","parentApplicationBundleIdentifier":"com.apple.Safari"}}"#)
    #expect(reader.track?.app == "com.apple.Safari")
}
