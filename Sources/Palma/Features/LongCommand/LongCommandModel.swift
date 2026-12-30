import Foundation
import Notices

/// The notice of a long command and the hook that reports it from zsh.
///
/// The text of a command may hold keys: never log it or write it to disk.
@MainActor
final class LongCommandModel: ObservableObject {
    private static let opening = Data("# >>> palma >>>\n".utf8)
    private static let closing = Data("# <<< palma <<<".utf8)
    private static let newline = UInt8(ascii: "\n")

    private let context: FeatureContext
    private let helperPath: String
    private let zshrc: EditableFile
    private let script: EditableFile

    @Published private(set) var isInstalled = false

    init(context: FeatureContext, helperPath: String = AgentsModel.helperPath) {
        self.context = context
        self.helperPath = helperPath
        zshrc = EditableFile(url: context.home.appendingPathComponent(".zshrc"))
        script = EditableFile(url: context.folder.appendingPathComponent("palma.zsh"))
        refresh()
    }

    /// Reads again what is on disk, which the person may have edited.
    func refresh() {
        let data = (try? zshrc.read()) ?? nil
        isInstalled = data.map { Self.block(in: $0) != nil } == true
            && FileManager.default.fileExists(atPath: script.url.path)
    }

    func install() throws {
        defer { refresh() }
        // Read first, so a file that cannot be read stops everything before any change.
        let original = try zshrc.read()
        let previousScript = try script.read()
        let newScript = Data(scriptText.utf8)
        if previousScript != newScript {
            try script.write(newScript, replacing: previousScript)
        }

        let line = "[ -r \(Self.quoted(script.url.path)) ] && source \(Self.quoted(script.url.path))\n"
        var block = Data([Self.newline])
        block += Self.opening
        block += Data(line.utf8)
        block += Self.closing
        block.append(Self.newline)

        let current = original ?? Data()
        guard current.range(of: block) == nil else { return }
        do {
            try zshrc.write(Self.removingBlocks(from: current) + block, replacing: original)
        } catch {
            if previousScript == nil { try? FileManager.default.removeItem(at: script.url) }
            throw error
        }
    }

    func remove() throws {
        defer { refresh() }
        if let original = try zshrc.read(), Self.block(in: original) != nil {
            try zshrc.write(Self.removingBlocks(from: original), replacing: original)
        }
        let manager = FileManager.default
        // The copy is of our own script, made when it changed.
        for url in [script.url, script.url.appendingPathExtension("palma-backup")]
        where manager.fileExists(atPath: url.path) {
            try manager.removeItem(at: url)
        }
    }

    func receive(text: String, seconds: Double, status: Int) {
        let command = text.trimmingCharacters(in: .whitespacesAndNewlines)
        // 130: the person stopped it, with Control+C.
        guard status != 130, !command.isEmpty, let duration = Self.duration(seconds) else { return }
        context.notices.post(Notice(id: UUID().uuidString, source: NoticeSource.longCommand.rawValue,
                                    title: status == 0 ? "Comando terminou" : "Comando falhou",
                                    detail: "\(command), \(duration)"))
    }

    /// `45 s`, `2 min 14 s` or `1 h 5 min`.
    private static func duration(_ seconds: Double) -> String? {
        guard let total = Int(exactly: seconds.rounded(.down)), total >= 0 else { return nil }
        if total < 60 { return "\(total) s" }
        if total < 3600 {
            return total % 60 == 0 ? "\(total / 60) min" : "\(total / 60) min \(total % 60) s"
        }
        let minutes = total % 3600 / 60
        return minutes == 0 ? "\(total / 3600) h" : "\(total / 3600) h \(minutes) min"
    }

    // MARK: - The block of .zshrc

    /// From the newline before the opening mark to the one after the closing mark.
    private static func block(in data: Data) -> Range<Data.Index>? {
        guard let start = data.range(of: opening),
              let end = data.range(of: closing, in: start.upperBound..<data.endIndex)
        else { return nil }
        var lower = start.lowerBound
        var upper = end.upperBound
        if lower > data.startIndex, data[lower - 1] == newline { lower -= 1 }
        if upper < data.endIndex, data[upper] == newline { upper += 1 }
        return lower..<upper
    }

    private static func removingBlocks(from data: Data) -> Data {
        var data = data
        while let range = block(in: data) {
            // Lines added after the block must not join a last line that had no newline.
            let joins = range.lowerBound > data.startIndex && data[range.lowerBound - 1] != newline
                && range.upperBound < data.endIndex
            data.replaceSubrange(range, with: joins ? [newline] : [])
        }
        return data
    }

    // MARK: - The script

    /// One word for the shell, whatever the path holds.
    private static func quoted(_ text: String) -> String {
        "'" + text.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }

    private var scriptText: String {
        """
        # Palma: avisa quando um comando demorado termina.
        typeset -g _palma_helper=\(Self.quoted(helperPath))

        """ + Self.hook
    }

    private static let hook = #"""
    # With a value: without one, sourcing again would print the variables.
    typeset -g _palma_command="${_palma_command-}" _palma_started="${_palma_started-}"

    zmodload zsh/datetime
    autoload -Uz add-zsh-hook

    _palma_preexec() {
      _palma_command=$1
      _palma_started=$EPOCHREALTIME
    }

    # Succeeds for programs that stay open while the person uses them.
    _palma_is_interactive() {
      emulate -L zsh
      local -a _palma_words
      _palma_words=(${(z)1})
      local _palma_word _palma_sudo= _palma_shell=
      while (( $#_palma_words )); do
        _palma_word=$_palma_words[1]
        if [[ $_palma_word =~ '^[A-Za-z_][A-Za-z0-9_]*\+?=' ]]; then
          shift _palma_words
        elif [[ $_palma_word == sudo ]]; then
          _palma_sudo=1
          shift _palma_words
        elif [[ -n $_palma_sudo && $_palma_word == -* ]]; then
          shift _palma_words
          case $_palma_word in
            -[ugpCDhrtRTU]) (( $#_palma_words )) && shift _palma_words ;;
            -s|-i) _palma_shell=1 ;;
          esac
        else
          break
        fi
      done
      # "sudo -s" and "sudo -i" open a shell.
      (( $#_palma_words )) || { [[ -n $_palma_shell ]]; return }
      case ${${(Q)_palma_words[1]}:t} in
        vim|nvim|vi|nano|emacs|less|more|man|top|htop|btop|ssh|mosh|tmux|screen|claude|codex|fzf|lazygit)
          return 0 ;;
        zsh|bash|sh|fish|dash|ksh|csh|tcsh|python|python3|ruby|irb|node|deno|bun|perl|php|lua|swift|julia|R|ghci|iex|erl)
          (( $#_palma_words == 1 )) ;;
        *)
          return 1 ;;
      esac
    }

    _palma_precmd() {
      local _palma_status=$?
      emulate -L zsh
      [[ -n $_palma_started ]] || return 0
      local _palma_text=$_palma_command
      local -i _palma_seconds=$(( EPOCHREALTIME - _palma_started ))
      _palma_command=
      _palma_started=
      if (( _palma_seconds >= 30 )) && [[ -x $_palma_helper ]] && ! _palma_is_interactive "$_palma_text"; then
        print -rn -- "$_palma_text" | "$_palma_helper" command-finished \
          --seconds $_palma_seconds --status $_palma_status >/dev/null 2>&1 &!
      fi
      return 0
    }

    add-zsh-hook preexec _palma_preexec
    add-zsh-hook precmd _palma_precmd

    """#
}
