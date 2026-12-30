import Foundation
import Notes

/// Quick notes written into the Markdown files of an Obsidian vault.
///
/// Only the vault, the destinations and the choice are saved. The text of a note
/// stays in memory and is never logged.
@MainActor
final class NotesModel: ObservableObject {
    struct Saved: Equatable {
        let text: String
        let destination: String
    }

    static let destinationLimit = 4

    private enum Key {
        static let vault = "notes.vault"
        static let destinations = "notes.destinations"
        static let destination = "notes.destination"
    }

    @Published private(set) var vault: URL?
    /// Paths of `.md` files relative to the vault.
    @Published private(set) var destinations: [String] = []
    @Published private(set) var destination: String?
    @Published var draft = ""
    /// Why the last save failed.
    @Published private(set) var message: String?
    /// Saved in this session, newest first.
    @Published private(set) var recent: [Saved] = []

    private let context: FeatureContext

    init(context: FeatureContext) {
        self.context = context
        vault = context.store.string(forKey: Key.vault).map { URL(fileURLWithPath: $0, isDirectory: true) }
        destinations = Self.accepted(context.store.stringArray(forKey: Key.destinations) ?? [])
        let chosen = context.store.string(forKey: Key.destination)
        destination = destinations.first { $0 == chosen } ?? destinations.first
    }

    func start() {}

    /// The file name without the folders and without `.md`.
    static func name(of path: String) -> String {
        ((path as NSString).lastPathComponent as NSString).deletingPathExtension
    }

    func setVault(_ url: URL?) {
        guard url?.standardizedFileURL.path != vault?.standardizedFileURL.path else { return }
        vault = url
        context.store.set(url?.path, forKey: Key.vault)
        setDestinations([])
    }

    func setDestinations(_ paths: [String]) {
        // The last failure may be about the destinations that are being replaced.
        message = nil
        destinations = Self.accepted(paths)
        context.store.set(destinations, forKey: Key.destinations)
        if let destination, destinations.contains(destination) { return }
        select(destinations.first)
    }

    func choose(_ destination: String) {
        guard destinations.contains(destination) else { return }
        message = nil
        select(destination)
    }

    @discardableResult
    func save() -> Bool {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return false }
        guard let vault else {
            message = "Escolha o cofre do Obsidian em Ajustes, Conexões."
            return false
        }
        guard let destination else {
            message = "Escolha onde salvar em Ajustes, Conexões."
            return false
        }
        do {
            try NoteWriter.append(text, to: vault.appendingPathComponent(destination), at: context.now())
        } catch {
            message = "Não deu para gravar em \(Self.name(of: destination))."
            return false
        }
        draft = ""
        message = nil
        recent = Array(([Saved(text: text, destination: destination)] + recent).prefix(2))
        return true
    }

    private func select(_ path: String?) {
        destination = path
        context.store.set(path, forKey: Key.destination)
    }

    /// Only `.md` files inside the vault, without repeats, up to the limit.
    private static func accepted(_ paths: [String]) -> [String] {
        var found: [String] = []
        for path in paths where found.count < destinationLimit {
            let isInside = !path.hasPrefix("/") && !(path as NSString).pathComponents.contains("..")
            if isInside, (path as NSString).pathExtension.lowercased() == "md", !found.contains(path) {
                found.append(path)
            }
        }
        return found
    }
}
