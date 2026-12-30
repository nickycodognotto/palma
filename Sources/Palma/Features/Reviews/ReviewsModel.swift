import AppKit
import DevKit
import Notices

/// The pull requests, of any repository, that ask for the review of the person.
@MainActor
final class ReviewsModel: ObservableObject {
    private enum Key {
        static let known = "reviews.known"
    }

    private let context: FeatureContext
    private let dev: DevModel
    private let run: DevModel.Runner

    @Published private(set) var requests: [ReviewRequest] = []

    private var isStarted = false
    private var timer: Timer?
    private var observer: NSObjectProtocol?

    // A slow reading never replaces the result of one that started after it.
    private var started = 0
    private var accepted = 0

    init(context: FeatureContext, dev: DevModel, run: @escaping DevModel.Runner = DevModel.runProgram) {
        self.context = context
        self.dev = dev
        self.run = run
    }

    func start() {
        guard !isStarted else { return }
        isStarted = true
        // The switches of the settings are saved in the store, so its changes turn the watch on and off.
        observer = NotificationCenter.default.addObserver(
            forName: UserDefaults.didChangeNotification, object: context.store, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.updateWatch() }
        }
        updateWatch()
    }

    func refresh() async {
        started += 1
        let ticket = started
        let data = await run("gh", ["search", "prs", "--review-requested=@me", "--state=open", "--archived=false",
                                    "--limit", "50", "--json", "number,title,url,repository"], nil)
        // A failed reading changes nothing.
        guard ticket > accepted, let data, let found = try? ReviewRequest.parse(gh: data) else { return }
        accepted = ticket

        // Saved, so that what arrived while the app was closed is still news.
        let known = context.store.stringArray(forKey: Key.known).map(Set.init)
        requests = found
        context.store.set(found.map(\.url), forKey: Key.known)
        // Without a previous reading, nothing is news.
        guard let known else { return }
        post(found.filter { !known.contains($0.url) })
    }

    func open(_ request: ReviewRequest) {
        guard let url = URL(string: request.url), url.scheme == "https" else { return }
        NSWorkspace.shared.open(url)
    }

    private func post(_ news: [ReviewRequest]) {
        guard !news.isEmpty else { return }
        let title = news.count == 1 ? "Pediram sua revisão" : "Pediram sua revisão em \(news.count) PRs"
        let notice = Notice(id: "github-review-\(news.map(\.url).joined(separator: " "))", source: "github",
                            title: title,
                            detail: news.map { "\($0.project), PR \($0.number)" }.joined(separator: "; "),
                            actions: ["Ver"])
        context.notices.post(notice) { [weak self] _ in
            guard let self else { return }
            dev.section = .github
            context.openTab(.dev)
        }
    }

    /// Reads in the background only while there is something to warn about.
    private func updateWatch() {
        let isWanted = isStarted
            && context.preferences.visibleTabs.contains(.dev)
            && context.preferences.isOn(.noticeGitHub)
        guard isWanted else {
            timer?.invalidate()
            timer = nil
            return
        }
        guard timer == nil else { return }
        let timer = Timer(timeInterval: 300, repeats: true) { [weak self] _ in
            Task { @MainActor in await self?.refresh() }
        }
        timer.tolerance = 30
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        Task { await refresh() }
    }
}
