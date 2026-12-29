import Foundation

/// Times each stretch the app spends in front of the player. Both calls may repeat (the system
/// reports becoming active after every banner or Control Center pull): only a real change counts.
struct ForegroundTimer {
    private(set) var since: Date?

    /// Whether this began a stretch.
    mutating func enter(at now: Date = .now) -> Bool {
        guard since == nil else { return false }
        since = now
        return true
    }

    /// The whole seconds of the stretch this ended, or nil when none was running.
    mutating func leave(at now: Date = .now) -> Int? {
        guard let start = since else { return nil }
        since = nil
        return max(0, Int(now.timeIntervalSince(start)))
    }

    /// Starts the running stretch over, so time before now is never reported.
    mutating func restart(at now: Date = .now) {
        if since != nil { since = now }
    }
}
