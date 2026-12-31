/// Which players count as music. The system also reports browsers and messengers.
public enum MusicApps {
    private static let known: Set<String> = [
        "com.apple.Music", "com.spotify.client", "com.deezer.deezer-desktop", "com.tidal.desktop",
        "com.amazon.music", "com.github.th-ch.youtube-music",
    ]

    /// `category` is the `LSApplicationCategoryType` of the app. One that is not found on the Mac
    /// cannot be judged, so it is shown.
    public static func isMusic(_ app: String, isInstalled: Bool, category: String?) -> Bool {
        known.contains(app) || !isInstalled || category == "public.app-category.music"
    }
}
