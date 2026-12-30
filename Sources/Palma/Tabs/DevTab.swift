import AppKit
import DevKit
import SwiftUI

struct DevTab: TabContent {
    static let height: CGFloat = 180
    @ObservedObject private var model: DevModel
    @ObservedObject private var reviews: ReviewsModel
    @Environment(\.setNotchTyping) private var setNotchTyping

    init(features: Features) {
        model = features.dev
        reviews = features.reviews
    }

    /// What is on screen. Changing it starts the reading again.
    private struct Shown: Equatable {
        let section: DevSection
        let folders: [URL]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            chips
            content.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Palette.card, in: RoundedRectangle(cornerRadius: 16))
        // Cancelled when the tab leaves the screen, which also ends the wait between readings.
        .task(id: Shown(section: model.section, folders: model.folders)) { await refresh() }
    }

    private func refresh() async {
        switch model.section {
        case .ports:
            while !Task.isCancelled {
                await model.refreshPorts()
                try? await Task.sleep(for: .seconds(5), tolerance: .seconds(1))
            }
        case .github:
            // At once: neither reading waits for the other.
            async let asked: Void = reviews.refresh()
            await model.refreshRequests()
            await asked
        case .projects:
            await model.refreshProjects()
        case .converter:
            break
        }
    }

    private var chips: some View {
        HStack(spacing: 5) {
            ForEach(DevSection.allCases, id: \.self) { section in
                Button(title(of: section)) { model.section = section }
                    .buttonStyle(DevChip(isSelected: model.section == section))
                    .accessibilityAddTraits(model.section == section ? .isSelected : [])
            }
            if model.section == .converter {
                Spacer(minLength: 0)
                ForEach(DevTool.allCases, id: \.self) { tool in
                    Button(title(of: tool)) { model.convert(tool) }
                        .buttonStyle(DevChip())
                }
            }
        }
    }

    @ViewBuilder private var content: some View {
        switch model.section {
        case .ports: ports
        case .github: requests
        case .projects: projects
        case .converter: converter
        }
    }

    // MARK: - Ports

    private var ports: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let message = model.portMessage {
                note(message).foregroundStyle(Palette.warning)
            }
            if model.ports.isEmpty {
                note(model.hasReadPorts ? "Nenhuma porta aberta." : "Lendo…")
            } else {
                list {
                    ForEach(model.ports, id: \.port) { port in
                        portRow(port)
                    }
                }
            }
        }
    }

    private func portRow(_ port: OpenPort) -> some View {
        row {
            Text(":\(String(port.port))")
                .font(.system(size: 13, weight: .semibold, design: .monospaced))
                .foregroundStyle(Color(red: 0x8f / 255, green: 0xc7 / 255, blue: 1))
                .frame(width: 56, alignment: .leading)
            Text(port.process)
                .fontWeight(.semibold)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
            FeedbackButton(title: "Abrir", done: "Abrindo",
                           label: "Abrir porta \(String(port.port))",
                           doneLabel: "Abrindo porta \(String(port.port))") { model.open(port) }
            Button("Encerrar") { Task { await model.close(port) } }
                .buttonStyle(DevChip())
                .accessibilityLabel("Encerrar \(port.process) na porta \(String(port.port))")
        }
    }

    // MARK: - GitHub

    @ViewBuilder private var requests: some View {
        // Those that ask for a review come first, with or without chosen folders.
        let asked = reviews.requests
        let askedURLs = Set(asked.map(\.url))
        // Without folders or without `gh`, the message says more than an old list of the projects.
        let others = model.folders.isEmpty || model.isGitHubMissing
            ? [] : model.requests.filter { !askedURLs.contains($0.pullRequest.url) }
        if !asked.isEmpty || !others.isEmpty {
            list {
                ForEach(asked, id: \.url) { request in
                    reviewRow(request)
                }
                // By position: two folders of one repository list the same pull request.
                ForEach(Array(others.enumerated()), id: \.offset) { _, request in
                    requestRow(request)
                }
            }
        } else if model.folders.isEmpty {
            noFolders
        } else if model.isGitHubMissing {
            note("Para ver os PRs, instale o GitHub CLI com “brew install gh” e depois rode “gh auth login” no Terminal.")
        } else if !model.hasReadRequests {
            note("Lendo…")
        } else if model.didRequestsFail {
            note("Não deu para ler os PRs. Confira no Terminal com “gh auth status”.")
        } else {
            note("Nenhum PR aberto.")
        }
    }

    private func reviewRow(_ request: ReviewRequest) -> some View {
        pullRow(title: request.title, project: request.project, number: request.number,
                state: "Pede sua revisão", color: Self.review) { reviews.open(request) }
    }

    private func requestRow(_ request: DevModel.Request) -> some View {
        let pull = request.pullRequest
        let (state, color) = appearance(of: pull.state)
        return pullRow(title: pull.title, project: request.project, number: pull.number,
                       state: state, color: color) { model.open(pull) }
    }

    private func pullRow(title: String, project: String, number: Int, state: String, color: Color,
                         action: @escaping () -> Void) -> some View {
        Button(action: action) {
            row {
                Circle().fill(color).frame(width: 9, height: 9).accessibilityHidden(true)
                (Text(title).fontWeight(.semibold)
                    + Text("  \(project), PR \(String(number))")
                        .font(.system(size: 13)).foregroundColor(Palette.dim))
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(state)
                    .font(.system(size: 13))
                    .foregroundStyle(color)
                    .fixedSize()
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Abre o PR no navegador")
    }

    private static let review = Color(red: 0xc9 / 255, green: 0xb8 / 255, blue: 1)

    private func appearance(of state: PullRequest.State) -> (String, Color) {
        switch state {
        case .failing: ("Testes quebraram", Palette.danger)
        case .ready: ("Pronto para mesclar", Palette.ok)
        case .running: ("Testes rodando", Palette.warning)
        case .waiting: ("Esperando revisão", Self.review)
        case .draft: ("Rascunho", Palette.dim)
        }
    }

    // MARK: - Projects

    private static let editor = "com.microsoft.VSCode"

    @ViewBuilder private var projects: some View {
        if model.folders.isEmpty {
            noFolders
        } else if model.projects.isEmpty {
            note(model.hasReadProjects
                ? "Nenhum projeto respondeu. Confira se as pastas são repositórios git."
                : "Lendo…")
        } else {
            let editor = NSWorkspace.shared.urlForApplication(withBundleIdentifier: Self.editor)
            list {
                ForEach(model.projects, id: \.folder.path) { project in
                    projectRow(project, editor: editor)
                }
            }
        }
    }

    private func projectRow(_ project: DevModel.Project, editor: URL?) -> some View {
        let name = project.folder.lastPathComponent
        let app = editor == nil ? "Finder" : "VS Code"
        let changes = project.status.changes
        return row {
            (Text(name).fontWeight(.semibold)
                + Text("  \(project.status.branch)").font(.system(size: 13)).foregroundColor(Palette.dim))
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(changes == 0 ? "tudo salvo" : changes == 1 ? "1 mudança" : "\(changes) mudanças")
                .font(.system(size: 13))
                .foregroundStyle(Palette.dim)
                .fixedSize()
            FeedbackButton(title: app, done: "Abrindo",
                           label: "Abrir \(name) no \(app)",
                           doneLabel: "Abrindo \(name) no \(app)") { open(project.folder, with: editor) }
        }
    }

    private func open(_ folder: URL, with editor: URL?) {
        if let editor {
            NSWorkspace.shared.open([folder], withApplicationAt: editor, configuration: NSWorkspace.OpenConfiguration())
        } else {
            NSWorkspace.shared.open(folder)
        }
    }

    // MARK: - Converter

    private var converter: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                TextField("Cole um texto", text: $model.input)
                    .textFieldStyle(.plain)
                    .autocorrectionDisabled()
                    .font(.system(size: 13, design: .monospaced))
                    .padding(.horizontal, 10)
                    .frame(height: 28)
                    .background(.white.opacity(0.1), in: RoundedRectangle(cornerRadius: 9))
                    .accessibilityLabel("Texto para converter")
                FeedbackButton(title: "Copiar", done: "Copiado",
                               label: "Copiar o resultado",
                               doneLabel: "Resultado copiado") { model.copyOutput() }
                    .disabled(model.output.isEmpty)
            }
            ScrollView {
                Text(model.output.isEmpty ? "Escolha uma ferramenta." : model.output)
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(Palette.secondary)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .onAppear { setNotchTyping(!model.input.isEmpty) }
        .onChange(of: model.input) { _, input in setNotchTyping(!input.isEmpty) }
        .onDisappear { setNotchTyping(false) }
    }

    // MARK: - Parts

    private var noFolders: some View {
        note("Escolha seus projetos em Ajustes, Conexões.")
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 13))
            .foregroundStyle(Palette.dim)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func list<Rows: View>(@ViewBuilder rows: () -> Rows) -> some View {
        ScrollView {
            LazyVStack(spacing: 4, content: rows)
        }
    }

    private func row<Parts: View>(@ViewBuilder parts: () -> Parts) -> some View {
        HStack(spacing: 10, content: parts)
            .font(.system(size: 14))
            .frame(minHeight: 34)
    }

    private func title(of section: DevSection) -> String {
        switch section {
        case .ports: "Portas"
        case .github: "GitHub"
        case .projects: "Projetos"
        case .converter: "Converter"
        }
    }

    private func title(of tool: DevTool) -> String {
        switch tool {
        case .json: "JSON"
        case .base64: "Base64"
        case .uuid: "UUID"
        case .date: "Data"
        case .color: "Cor"
        }
    }
}

/// A chip that says for a moment what it has just done.
private struct FeedbackButton: View {
    let title: String
    let done: String
    let label: String
    let doneLabel: String
    let action: () -> Void
    @State private var taps = 0
    @State private var isDone = false

    var body: some View {
        Button(isDone ? done : title) {
            action()
            isDone = true
            taps += 1
        }
        .buttonStyle(DevChip())
        .accessibilityLabel(isDone ? doneLabel : label)
        // A new tap starts the wait again.
        .task(id: taps) {
            guard isDone else { return }
            try? await Task.sleep(for: .milliseconds(900))
            if !Task.isCancelled { isDone = false }
        }
    }
}

/// The small rounded button of the Dev tab.
private struct DevChip: ButtonStyle {
    var isSelected = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .semibold))
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 10)
            .frame(minHeight: 26)
            .foregroundStyle(isSelected ? Color(red: 0x26 / 255, green: 0x15 / 255, blue: 0x0a / 255) : .white)
            .background(isSelected ? Color(red: 0xed / 255, green: 0xbd / 255, blue: 0x8c / 255)
                                   : .white.opacity(configuration.isPressed ? 0.2 : 0.12),
                        in: RoundedRectangle(cornerRadius: 9))
            .contentShape(Rectangle())
    }
}
