import Foundation
import LocalLink

/// One model for each feature.
///
/// Creating them only reads what was saved. Everything that watches the Mac, runs
/// programs or schedules time begins in `start()`.
@MainActor
final class Features {
    let context: FeatureContext
    let music: MusicModel
    let clock: ClockModel
    let agents: AgentsModel
    let tray: TrayModel
    let clips: ClipsModel
    let notes: NotesModel
    let coffee: CoffeeModel
    let dev: DevModel
    let system: SystemModel
    let power: PowerModel
    let volume: VolumeModel
    let activity: ActivityModel
    let permissions: PermissionsModel
    let quota: QuotaModel
    let longCommands: LongCommandModel
    let terminal: TerminalModel
    let sound: SoundModel
    let screenshots: ScreenshotsModel
    let reviews: ReviewsModel
    let updates: UpdatesModel

    var notices: NoticeCenter { context.notices }

    init(context: FeatureContext) {
        self.context = context
        music = MusicModel(context: context)
        clock = ClockModel(context: context)
        agents = AgentsModel(context: context)
        tray = TrayModel(context: context)
        clips = ClipsModel(context: context)
        notes = NotesModel(context: context)
        coffee = CoffeeModel(context: context)
        dev = DevModel(context: context)
        system = SystemModel(context: context)
        power = PowerModel(context: context)
        volume = VolumeModel(context: context)
        activity = ActivityModel(context: context, music: music, clock: clock, agents: agents, coffee: coffee)
        permissions = PermissionsModel(context: context, agents: agents)
        quota = QuotaModel(context: context)
        longCommands = LongCommandModel(context: context)
        terminal = TerminalModel(context: context)
        sound = SoundModel(context: context)
        screenshots = ScreenshotsModel(context: context, tray: tray)
        reviews = ReviewsModel(context: context, dev: dev)
        updates = UpdatesModel(context: context)
        agents.onWorkingChange = { [weak coffee] isWorking in coffee?.agentsWorkingChanged(isWorking) }
        connectCommands()
    }

    /// The commands of `palma` that belong to other features arrive through the agents.
    private func connectCommands() {
        agents.onCommand = { [weak longCommands, weak quota] command in
            switch command {
            case let .commandFinished(text, seconds, status):
                longCommands?.receive(text: text, seconds: seconds, status: status)
            case let .quota(payload):
                quota?.receive(payload)
            default:
                break
            }
        }
        agents.onRequest = { [weak permissions] command, reply in
            guard let permissions else { return }
            switch command {
            case let .permission(_, payload):
                let id = permissions.receive(payload) { data in reply.send(data ?? Data()) }
                guard let id else { return }
                reply.whenCancelled { [weak permissions] in
                    DispatchQueue.main.async {
                        MainActor.assumeIsolated { permissions?.cancel(id) }
                    }
                }
            default:
                break
            }
        }
        agents.isAskingPermission = { [weak permissions] session in
            permissions?.isAsking(session: session) ?? false
        }
    }

    func start() {
        context.ringClock = { ClockSound.ring() }
        context.silenceClock = { ClockSound.silence() }
        music.start()
        clock.start()
        agents.start()
        tray.start()
        clips.start()
        notes.start()
        coffee.start()
        dev.start()
        system.start()
        power.start()
        volume.start()
        activity.start()
        terminal.start()
        sound.start()
        screenshots.start()
        reviews.start()
    }

    /// The settings window changed tabs or switches.
    func preferencesChanged() {
        notices.preferencesChanged()
        activity.refresh()
        permissions.preferencesChanged()
        volume.updateKeys()
        screenshots.preferencesChanged()
    }
}
