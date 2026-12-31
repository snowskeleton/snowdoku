import Aptabase
import Foundation
import SudokuCore

/// Anonymous usage metrics, sent to our self-hosted Aptabase (metrics.lyonslabs.net). Aptabase keeps
/// no user or device ID: each event carries only its own properties plus the OS, app version and
/// locale, and a session ID that changes every hour.
///
/// TestFlight and App Store builds send; Debug builds never do (except with `-sendMetrics`, marked as
/// debug, to check new events), and neither do tests. Players can turn it off (Settings → Analytics,
/// `isAnalyticsDisabled`). Every event goes through here, never `Aptabase` directly.
@MainActor
enum Metrics {
    /// The kind of reminder whose tap began this visit; every event until the player leaves carries it.
    static var visitReminder: String?

    private static let appKey = "A-SH-7212087415"
    private static let host = "https://metrics.lyonslabs.net"
    static let disabledKey = "isAnalyticsDisabled"

    /// Whether this build sends at all: release builds, outside tests. (Solve reports have their own
    /// rule, `ReportUploader.buildSends`: Debug builds send those too.)
    static let buildSends: Bool = {
        let env = ProcessInfo.processInfo.environment
        if env["XCTestConfigurationFilePath"] != nil || env["SNOWDOKU_NO_ANIMATIONS"] != nil { return false }
        #if DEBUG
        return ProcessInfo.processInfo.arguments.contains("-sendMetrics")
        #else
        return true
        #endif
    }()

    /// The player hasn't turned off Settings → Analytics.
    static var playerAllows: Bool { !UserDefaults.standard.bool(forKey: disabledKey) }

    private static var isEnabled: Bool { buildSends && playerAllows }

    private static var started = false

    /// Whether an event tracked now goes out.
    static var sends: Bool { started && isEnabled }

    /// Called once at launch, on the main thread. The SDK starts even when the player has turned
    /// metrics off, so turning them back on works at once; nothing is sent while off.
    static func start() {
        guard buildSends else { return }
        #if DEBUG
        Aptabase.shared.initialize(appKey: appKey, with: InitOptions(host: host, trackingMode: .asDebug))
        #else
        Aptabase.shared.initialize(appKey: appKey, with: InitOptions(host: host))
        #endif
        started = true
        observeForeground()
        Task {
            track("app_started", ["channel": await BuildChannel.resolve()])
            settingsSnapshot()
        }
    }

    static func track(_ event: String, _ props: [String: any Value] = [:]) {
        guard started, isEnabled else { return }
        var props = props
        props["channel"] = BuildChannel.current
        if let visitReminder { props["from_reminder"] = visitReminder }
        #if os(iOS)
        // Every event says which ad group it's from and how many days in, so the groups can be compared.
        props["ad_group"] = AdGroup.current.rawValue
        if let day = AdGroup.day() { props["ad_day"] = day }
        #endif
        Aptabase.shared.trackEvent(event, with: props)
    }

    /// A handled failure, for the server's Errors page.
    static func error(_ error: any Error) {
        guard started, isEnabled else { return }
        Aptabase.shared.trackError(error)
    }

    /// Reports an error from any thread (the bundled data loads lazily, off the main actor).
    nonisolated static func report(_ e: any Error) {
        Task { @MainActor in error(e) }
    }

    /// The switch in Settings → Analytics. Turning off sends one last event saying so (and turning
    /// on, one saying that), so the opt-out rate is visible. It also covers solve reports: turning
    /// off drops every report still queued.
    static func setDisabled(_ disabled: Bool) {
        if disabled { track("analytics_disabled"); ReportUploader.shared.discardAll() }
        UserDefaults.standard.set(disabled, forKey: disabledKey)
        if !disabled { restartForegroundTimer(); track("analytics_enabled") }
        // Reminders are held back only while they're measured.
        Reminders.shared.replan()
    }

    // MARK: Games

    static func gameStarted(_ g: Game) {
        track("game_started", properties(of: g))
    }

    static func gameCompleted(_ g: Game) {
        var p = properties(of: g)
        p["seconds"] = Int(g.elapsed())
        p["hints"] = g.hintsUsed
        p["mistakes"] = g.mistakes
        track("game_completed", p)
        firstPuzzle(p)
    }

    /// An unfinished game replaced by a new one in its slot, never to be finished.
    static func gameAbandoned(_ r: GameRecord) {
        let empty = r.puzzle.cells.filter { $0 == 0 }.count
        let filled = (0..<81).filter { r.puzzle.cells[$0] == 0 && r.journal.values[$0] != 0 }.count
        track("game_abandoned", ["kind": kind(drill: r.drill != nil, campaign: r.campaign != nil, daily: r.dailyKey != nil,
                                              imported: r.imported == true),
                                 "tier": r.difficulty.name, "level": r.level?.name ?? r.difficulty.name,
                                 "minutes": Int(r.elapsed / 60),
                                 "percent_filled": empty == 0 ? 0 : filled * 100 / empty])
    }

    /// Each hint level the player reaches (a reopened hint at the same level isn't counted again).
    static func hint(_ g: Game, _ h: HintSession) {
        var p = properties(of: g)
        p["hint_level"] = String(describing: h.level)
        switch h.hint {
        case .step(let s, _): p["hint"] = "step"; p["hint_technique"] = s.technique.name
        case .move(let m): p["hint"] = "move"; p["hint_technique"] = m.title
        case .wrongValues: p["hint"] = "wrong_values"
        case .clashingNotes: p["hint"] = "clashing_notes"
        case .missingCandidates: p["hint"] = "missing_notes"
        case .unfinishedNotes: p["hint"] = "unfinished_notes"
        case .solved: p["hint"] = "solved"
        @unknown default: p["hint"] = "other"
        }
        track("hint_shown", p)
    }

    /// Guided mode turned on or off from the game menu.
    static func guided(_ g: Game, on: Bool) {
        track(on ? "guide_started" : "guide_stopped", properties(of: g))
    }

    /// A drill's move was found.
    static func drillFound(_ g: Game) {
        var p = properties(of: g)
        p["seconds"] = Int(g.elapsed())
        p["hints"] = g.hintsUsed
        p["mistakes"] = g.mistakes
        track("drill_found", p)
    }

    /// What kind of game it is and how hard, the properties every game event shares.
    private static func properties(of g: Game) -> [String: any Value] {
        var p: [String: any Value] = ["kind": kind(drill: g.drill != nil, campaign: g.campaign != nil, daily: g.dailyKey != nil,
                                                   imported: g.imported),
                                      "tier": g.difficulty.name, "level": g.levelName]
        if let t = g.drill?.technique { p["technique"] = t.name }
        if let t = g.practice { p["technique"] = t.name }
        if let c = g.campaign { p["chapter"] = c.chapter; p["step"] = c.step.key }
        if g.isOnboarding { p["kind"] = "onboarding" }
        // A game played with the guide at any point (`Game.wasGuided`).
        if g.wasGuided { p["guided"] = "yes" }
        return p
    }

    private static func kind(drill: Bool, campaign: Bool, daily: Bool, imported: Bool) -> String {
        drill ? "drill" : campaign ? "campaign" : daily ? "daily" : imported ? "imported" : "free_play"
    }

    // MARK: Campaign, lessons, library

    static func chapterFinished(_ chapter: String) { track("chapter_finished", ["chapter": chapter]) }

    static func lessonOpened(_ chapter: String, fromLibrary: Bool) {
        track("lesson_opened", ["chapter": chapter, "from": fromLibrary ? "library" : "campaign"])
    }

    static func techniqueOpened(_ t: Technique) { track("technique_opened", ["technique": t.name]) }

    // MARK: Import

    /// A picture or text was read. `found` is whether a grid was there at all.
    static func importRead(source: String, found: Bool, clues: Int, unsure: Int) {
        track("import_read", ["source": source, "found": found ? "yes" : "no", "clues": clues, "unsure": unsure])
    }

    /// The reviewed puzzle went to the board. `corrected` counts the cells the player changed from what was read.
    static func importPlayed(source: String, clues: Int, corrected: Int) {
        track("import_played", ["source": source, "clues": clues, "corrected": corrected])
    }

    #if os(iOS)
    // MARK: Ads

    /// Once per calendar day the app is used. With no user ID, this is what counts installs: the ones with
    /// `ad_day` 7 over the ones with `ad_day` 0 is the share still playing after a week (`Docs/ad-groups.md`).
    static func activeDay() {
        // The player's own day, as `ad_day` counts it, not the dailies' UTC one.
        let d = UserDefaults.standard, today = AdGroup.dayKey()
        guard sends, d.string(forKey: "metricsActiveDay").map({ $0 < today }) ?? true else { return }
        track("active_day", ["ads": Ads.areOnNow ? "on" : "off", "plus": Plus.shared.isActive ? "yes" : "no"])
        d.set(today, forKey: "metricsActiveDay")
    }

    static func plusOpened() { track("plus_opened") }
    static func plusSubscribed(yearly: Bool) { track("plus_subscribed", ["plan": yearly ? "yearly" : "monthly"]) }
    #endif

    // MARK: Onboarding and settings

    static func onboardingStarted(_ level: OnboardingLevel) { track("onboarding_level", ["level": level.rawValue]) }

    /// Each step shown, so the last one says where a player who never finished stopped.
    static func onboardingStep(_ step: String, _ level: OnboardingLevel?) {
        track("onboarding_step", ["step": step, "level": level?.rawValue ?? "none"])
    }

    static func onboardingFinished(_ level: OnboardingLevel?) {
        track("onboarding_finished", ["level": level?.rawValue ?? "none", "play_style": PlayStyle.current()?.rawValue ?? "custom"])
    }

    /// The first puzzle finished since the introduction, once per install.
    private static func firstPuzzle(_ p: [String: any Value]) {
        guard let level = OnboardingLevel.current(), !UserDefaults.standard.bool(forKey: "firstPuzzleFinished") else { return }
        UserDefaults.standard.set(true, forKey: "firstPuzzleFinished")
        track("first_puzzle_finished", p.merging(["onboarding": level.rawValue]) { _, new in new })
    }

    /// Every setting's value, at most once a day, so the dashboard shows what players keep.
    static func settingsSnapshot() {
        let d = UserDefaults.standard
        let today = DailySchedule.key()
        guard d.string(forKey: "metricsSettingsDay") != today else { return }
        var p: [String: any Value] = ["play_style": PlayStyle.current(in: d).map { "\($0)" } ?? "custom"]
        for setting in PlayStyle.table {
            switch PlayStyle.value(of: setting, in: d) {
            case .bool(let b): p[setting.key] = b ? "on" : "off"
            case .string(let s): p[setting.key] = s
            }
        }
        func flag(_ key: String, _ standard: Bool) -> String { (d.object(forKey: key) == nil ? standard : d.bool(forKey: key)) ? "on" : "off" }
        p["padLayout"] = d.string(forKey: "padLayout") ?? PadLayout.standard.rawValue
        p["solvingMethod"] = d.string(forKey: "solvingMethod") ?? SolvingMethod.standard.rawValue
        p["dragNotes"] = flag("dragNotes", true)
        p["showTimer"] = flag("showTimer", true)
        p["appearance"] = d.string(forKey: "appearance") ?? Appearance.system.rawValue
        p["glassHighlights"] = flag(GlassHighlights.key, true)
        #if os(iOS)
        p["ads"] = Ads.areOn(unlocked: Ads.isUnlocked, wanted: d.bool(forKey: Ads.showsKey)) ? "on" : "off"
        #endif
        p["reminders"] = Reminders.wasOn ? "on" : "off"
        p["shiftClickNotes"] = flag("shiftClickNotes", true)
        p["autoCompleteThreshold"] = d.object(forKey: "autoCompleteThreshold") == nil ? 15 : d.integer(forKey: "autoCompleteThreshold")
        track("settings", p)
        if started && isEnabled { d.set(today, forKey: "metricsSettingsDay") }
    }
}
