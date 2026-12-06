import Aptabase
import Foundation

/// Anonymous usage metrics, sent to our self-hosted Aptabase (metrics.lyonslabs.net). Aptabase keeps
/// no user or device ID: each event carries only its own properties plus the OS, app version and
/// locale, and a session ID that changes every hour. Debug builds are marked as such by the SDK, so
/// they show up apart from release data. Tests and DEBUG launch arguments send nothing.
@MainActor
enum Metrics {
    private static let appKey = "A-SH-7212087415"
    private static let host = "https://metrics.lyonslabs.net"

    /// Whether events are sent at all: off under unit and UI tests and the screen-opening launch arguments.
    static let isEnabled: Bool = {
        let env = ProcessInfo.processInfo.environment
        if env["XCTestConfigurationFilePath"] != nil || env["SNOWDOKU_NO_ANIMATIONS"] != nil { return false }
        #if DEBUG
        let quiet = ["-puzzle", "-demo", "-drill", "-campaign", "-technique", "-lesson", "-replay", "-importImage", "-dumpLessons"]
        if ProcessInfo.processInfo.arguments.contains(where: quiet.contains) { return false }
        #endif
        return true
    }()

    /// Called once at launch, on the main thread.
    static func start() {
        guard isEnabled else { return }
        Aptabase.shared.initialize(appKey: appKey, with: InitOptions(host: host))
        track("app_started")
    }

    static func track(_ event: String, _ props: [String: any Value] = [:]) {
        guard isEnabled else { return }
        Aptabase.shared.trackEvent(event, with: props)
    }

    // MARK: Events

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

    /// What kind of game it is and how hard, the properties every game event shares.
    private static func properties(of g: Game) -> [String: any Value] {
        let kind = g.drill != nil ? "drill" : g.campaign != nil ? "campaign" : g.dailyKey != nil ? "daily"
            : g.imported ? "imported" : "free_play"
        var p: [String: any Value] = ["kind": kind, "tier": g.difficulty.name, "level": g.levelName]
        if let t = g.drill?.technique { p["technique"] = t.name }
        if let c = g.campaign { p["chapter"] = c.chapter; p["step"] = c.step.key }
        return p
    }
}
