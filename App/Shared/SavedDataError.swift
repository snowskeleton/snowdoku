import Foundation

/// Saved progress (games, statistics, campaign) that no longer decodes, so the player lost it.
/// Reported to the metrics server's Errors page (`Metrics.report`).
struct SavedDataError: Error, CustomStringConvertible {
    let key: String
    let underlying: String

    init(_ key: String, _ underlying: any Error) {
        self.key = key
        self.underlying = String(describing: underlying)
    }

    var description: String { "\(key): \(underlying)" }
}
