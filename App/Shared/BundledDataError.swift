import Foundation

/// A file bundled with the app (puzzles, drills, campaign, changelog) that is missing or doesn't
/// decode, reported to the metrics server's Errors page (`Metrics.report`).
struct BundledDataError: Error, CustomStringConvertible {
    let file: String
    let underlying: String?

    init(_ file: String, _ underlying: (any Error)? = nil) {
        self.file = file
        self.underlying = underlying.map { String(describing: $0) }
    }

    var description: String { "\(file): " + (underlying ?? "missing from the bundle") }
}
