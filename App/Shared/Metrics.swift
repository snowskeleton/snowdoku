import Aptabase
import Foundation
import StoreKit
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
    private static let appKey = "A-SH-7212087415"
    private static let host = "https://metrics.lyonslabs.net"
    static let disabledKey = "isAnalyticsDisabled"

    /// Whether this build sends at all: release builds, outside tests. Solve reports
    /// (`ReportUploader`) follow it too.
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
        Task {
            track("app_started", ["channel": await channel()])
            settingsSnapshot()
        }
    }

    static func track(_ event: String, _ props: [String: any Value] = [:]) {
        guard started, isEnabled else { return }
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
        if !disabled { track("analytics_enabled") }
    }

    /// TestFlight, the App Store, or a debug build.
    private static func channel() async -> String {
        #if DEBUG
        return "debug"
        #else
        if let result = try? await AppTransaction.shared {
            switch result {
            case .verified(let t), .unverified(let t, _): return t.environment == .production ? "app_store" : "testflight"
            }
        }
        // AppTransaction can fail (it did on a TestFlight build 18). The receipt's file name still
        // tells them apart: TestFlight installs get a sandbox receipt.
        return receiptName.map { $0 == "sandboxReceipt" ? "testflight" : "app_store" } ?? "unknown"
        #endif
    }

    /// The App Store receipt's file name ("receipt" or "sandboxReceipt"). The API is deprecated
    /// but still filled in, and it's only a fallback.
    private static var receiptName: String? { Bundle.main.appStoreReceiptURL?.lastPathComponent }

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
        case .wrongValues: p["hint"] = "wrong_values"
        case .clashingNotes: p["hint"] = "clashing_notes"
        case .missingCandidates: p["hint"] = "missing_notes"
        case .unfinishedNotes: p["hint"] = "unfinished_notes"
        case .solved: p["hint"] = "solved"
        @unknown default: p["hint"] = "other"
        }
        track("hint_shown", p)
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

    // MARK: Onboarding and settings

    static func introFinished(customize: Bool) {
        track("intro_finished", ["choice": customize ? "customize" : "start_playing"])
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
        p["dragNotes"] = flag("dragNotes", true)
        p["showTimer"] = flag("showTimer", true)
        p["shiftClickNotes"] = flag("shiftClickNotes", true)
        p["autoCompleteThreshold"] = d.object(forKey: "autoCompleteThreshold") == nil ? 15 : d.integer(forKey: "autoCompleteThreshold")
        track("settings", p)
        if started && isEnabled { d.set(today, forKey: "metricsSettingsDay") }
    }
}
