import Foundation

/// A new game's givens arriving on the board one after another, each in a bubble that pops
/// (`DealView` draws it). Only a look: the game's board is complete from the start, and the player's
/// first action ends the deal (`Game.finishDeal`).
struct Deal: Identifiable, Equatable {
    let id = UUID()
    /// The cells, in the order they arrive.
    let order: [Int]
    /// Seconds from one digit to the next.
    let interval: Double

    /// The setting, in milliseconds (Settings → Dealing, developer only).
    static let intervalKey = "dealInterval"
    static let defaultInterval = 40.0
    static let intervals = 10.0...500.0

    init(cells: [Int], interval: Double = Prefs.dealInterval / 1000) {
        var rng = SystemRandomNumberGenerator()
        order = Self.spread(cells, using: &rng)
        self.interval = interval
    }

    /// The board stays empty this long first, while the page slides in.
    static let leadIn = 0.35

    /// When a digit's bubble starts to grow, in seconds from the start of the deal.
    func launch(_ i: Int) -> Double { Self.leadIn + Double(i) * interval }

    /// Everything has landed and every bubble has popped.
    var duration: Double { launch(max(order.count - 1, 0)) + DealBubble.duration }

    /// The cells shuffled so they come in evenly all over the board: each next one is the best of a
    /// few picked at random, the one farthest from those before it, the latest counting most. So a
    /// digit on the left tends to be followed by one on the right, but never in a fixed pattern.
    static func spread(_ cells: [Int], choices: Int = 5, using rng: inout some RandomNumberGenerator) -> [Int] {
        var left = cells.shuffled(using: &rng)
        var order: [Int] = []
        // How crowded each cell is by the digits already out; older ones fade from it.
        var crowding = Array(repeating: 0.0, count: 81)
        while !left.isEmpty {
            // `left` is in random order, so its first few are a random sample.
            let best = left.indices.prefix(choices).min { crowding[left[$0]] < crowding[left[$1]] }!
            let next = left.remove(at: best)
            order.append(next)
            left.shuffle(using: &rng)
            for c in 0..<81 {
                let dr = Double(c / 9 - next / 9), dc = Double(c % 9 - next % 9)
                crowding[c] = crowding[c] * 0.8 + 1 / (1 + dr * dr + dc * dc)
            }
        }
        return order
    }
}
