/// Tells the screenshots saved by macOS apart from other files, by name.
public enum Screenshots {
    private static let prefixes = ["Captura de Tela ", "Screenshot ", "Screen Shot "]

    /// Names that begin with a dot are temporary files and match no prefix.
    public static func isScreenshot(fileName: String) -> Bool {
        fileName.hasSuffix(".png") && prefixes.contains { fileName.hasPrefix($0) }
    }
}
