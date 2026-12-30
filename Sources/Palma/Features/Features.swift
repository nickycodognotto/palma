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
        agents.onWorkingChange = { [weak coffee] isWorking in coffee?.agentsWorkingChanged(isWorking) }
    }

    func start() {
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
    }

    /// The settings window changed tabs or switches.
    func preferencesChanged() {
        notices.preferencesChanged()
        activity.refresh()
    }
}
