import Foundation

/// Looks for a new version on GitHub, only when the settings open or the person asks.
/// The request carries nothing about the person: it reads a public page.
@MainActor
final class UpdatesModel: ObservableObject {
    enum Status: Equatable { case unknown, checking, current, available(String), failed }

    nonisolated static let installer =
        URL(string: "https://github.com/nickycodognotto/palma/releases/latest/download/Palma.dmg")!
    nonisolated private static let latest =
        URL(string: "https://api.github.com/repos/nickycodognotto/palma/releases/latest")!
    private static let key = "updates.automatic"
    /// Opening the settings again soon does not ask again.
    private static let pause: TimeInterval = 600

    /// Nil outside Palma.app.
    let version: String?
    @Published private(set) var status = Status.unknown
    @Published private(set) var isAutomatic: Bool

    private let context: FeatureContext
    private let fetch: @Sendable () async throws -> Data
    private var checkedAt: Date?

    convenience init(context: FeatureContext) {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
        self.init(context: context, version: AgentsModel.isInsideApp ? version : nil, fetch: Self.download)
    }

    init(context: FeatureContext, version: String?, fetch: @escaping @Sendable () async throws -> Data) {
        self.context = context
        self.version = version
        self.fetch = fetch
        isAutomatic = context.store.object(forKey: Self.key) as? Bool ?? true
    }

    func setAutomatic(_ on: Bool) {
        isAutomatic = on
        context.store.set(on, forKey: Self.key)
    }

    func settingsOpened() async {
        guard isAutomatic else { return }
        if let checkedAt, abs(context.now().timeIntervalSince(checkedAt)) < Self.pause { return }
        await check()
    }

    func check() async {
        guard let version, status != .checking else { return }
        let before = status
        status = .checking
        do {
            let release = try JSONDecoder().decode(Release.self, from: await fetch())
            guard let found = Self.numbers(release.tag_name), let mine = Self.numbers(version) else {
                throw URLError(.cannotParseResponse)
            }
            checkedAt = context.now()
            // Without its installer, the version is still being published.
            let isReady = release.assets.contains { $0.name == Self.installer.lastPathComponent }
            status = isReady && mine.lexicographicallyPrecedes(found)
                ? .available(found.map(String.init).joined(separator: ".")) : .current
        } catch {
            // A version already found is still there without internet.
            if case .available = before { status = before } else { status = .failed }
        }
    }

    private struct Release: Decodable {
        struct Asset: Decodable { let name: String }
        let tag_name: String
        let assets: [Asset]
    }

    /// "v0.2.0" is [0, 2, 0]. Nil for anything else.
    nonisolated static func numbers(_ version: String) -> [Int]? {
        let parts = version.drop { $0 == "v" }.split(separator: ".", omittingEmptySubsequences: false)
        let numbers = parts.compactMap { Int($0) }
        return parts.count == 3 && numbers.count == 3 ? numbers : nil
    }

    nonisolated static func download() async throws -> Data {
        let session = URLSession(configuration: .ephemeral)
        defer { session.finishTasksAndInvalidate() }
        let request = URLRequest(url: latest, timeoutInterval: 15)
        let (data, response) = try await session.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return data
    }
}
