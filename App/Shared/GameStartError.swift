import Foundation

/// A game that couldn't start for want of data (no puzzle for a level, a drill or campaign puzzle
/// without one solution). The player sees the message; the metrics server's Errors page gets it too.
struct GameStartError: Error, CustomStringConvertible {
    let description: String
}
