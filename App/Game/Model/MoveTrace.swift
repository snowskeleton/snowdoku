import Foundation

/// One player action on a `Game`, for the developer move log (`MoveLog`, DEBUG builds on the Mac and in the simulator).
/// A `Game` input method opens one with `trace` and ends it on the way out; only the outermost
/// call is logged, with the board as it left it. Everywhere else it does nothing.
@MainActor
struct MoveTrace {
    #if DEBUG && (os(macOS) || targetEnvironment(simulator))
    let game: Game?
    let op: String
    let args: [String: Any]
    #endif

    func end() {
        #if DEBUG && (os(macOS) || targetEnvironment(simulator))
        MoveLog.end(self)
        #endif
    }
}

extension Game {
    /// Opens a trace of the action `op`, which also ends the deal of a new game; call `end()` on it (with `defer`) when the action is done.
    func trace(_ op: String, _ args: @autoclosure () -> [String: Any] = [:]) -> MoveTrace {
        finishDeal()
        #if DEBUG && (os(macOS) || targetEnvironment(simulator))
        return MoveLog.begin(self, op, args())
        #else
        return MoveTrace()
        #endif
    }

    /// Logs a property the views set directly (selection, armed digit, …), unless an action set it.
    func traceSet(_ op: String, _ args: @autoclosure () -> [String: Any] = [:]) {
        finishDeal()
        #if DEBUG && (os(macOS) || targetEnvironment(simulator))
        guard MoveLog.depth == 0 else { return }
        MoveLog.begin(self, op, args()).end()
        #endif
    }
}
