import SwiftUI

/// Numbers arriving on the board one after another, each in a bubble that pops (`DealView` draws
/// it): a new game's givens, or the candidates Fill adds, a cell's together. Only a look: the board
/// is complete from the start. It can't be skipped (the board and keys take no input until it's
/// done, and the clock waits), but Settings → Appearance turns it off.
struct Deal: Identifiable, Equatable {
    enum Kind { case givens, notes }

    let id = UUID()
    let kind: Kind
    /// The cells, in the order they arrive.
    let order: [Int]
    /// The beat each of them arrives on: givens one to a beat, notes two or three.
    let beats: [Int]
    /// Seconds from one beat to the next.
    let interval: Double

    /// Settings → Appearance → Animated numbers.
    static let key = "animatedNumbers"
    /// Whether numbers are dealt at all: the setting, unless something turns animations off.
    @MainActor static var isOn: Bool {
        #if os(macOS)
        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        #else
        let reduceMotion = UIAccessibility.isReduceMotionEnabled
        #endif
        return Prefs.bool(key, true) && !reduceMotion && !SnowdokuApp.noAnimations
    }

    /// The speed, in milliseconds (Settings → Dealing, developer only).
    static let intervalKey = "dealInterval"
    static let defaultInterval = 150.0
    static let intervals = 10.0...500.0

    init(_ kind: Kind, cells: [Int], interval: Double = Prefs.dealInterval / 1000) {
        var rng = SystemRandomNumberGenerator()
        let dealt = Self.spread(cells, perBeat: kind == .givens ? 1...1 : 2...3, using: &rng)
        self.kind = kind
        order = dealt.map(\.cell)
        beats = dealt.map(\.beat)
        self.interval = interval
    }

    /// A new board stays empty this long first, while the page slides in.
    private var leadIn: Double { kind == .givens ? 0.35 : 0 }

    /// When the bubble of the `i`th cell starts to grow, in seconds from the start of the deal.
    func launch(_ i: Int) -> Double { leadIn + Double(beats[i]) * interval }

    /// Everything has landed and every bubble has popped.
    var duration: Double { leadIn + Double(beats.last ?? 0) * interval + DealBubble.duration }

    /// The cells shuffled so they come in evenly all over the board: each next one is the best of a
    /// few picked at random, the one farthest from those before it, the latest counting most. So a
    /// digit on the left tends to be followed by one on the right, but never in a fixed pattern.
    /// Each beat takes a random number of them from `perBeat`, never two from the same box (so
    /// fewer, when too few boxes are left).
    static func spread(_ cells: [Int], perBeat: ClosedRange<Int> = 1...1, choices: Int = 5,
                       using rng: inout some RandomNumberGenerator) -> [(cell: Int, beat: Int)] {
        var left = cells.shuffled(using: &rng)
        var dealt: [(cell: Int, beat: Int)] = []
        // How crowded each cell is by the digits already out; older ones fade from it.
        var crowding = Array(repeating: 0.0, count: 81)
        var beat = 0
        while !left.isEmpty {
            var boxes: Set<Int> = []
            for _ in 0..<Int.random(in: perBeat, using: &rng) {
                // `left` is in random order, so its first few are a random sample.
                let sample = left.indices.lazy.filter { !boxes.contains(GlassHighlights.box(of: left[$0])) }.prefix(choices)
                guard let best = sample.min(by: { crowding[left[$0]] < crowding[left[$1]] }) else { break }
                let next = left.remove(at: best)
                dealt.append((next, beat))
                boxes.insert(GlassHighlights.box(of: next))
                left.shuffle(using: &rng)
                for c in 0..<81 {
                    let dr = Double(c / 9 - next / 9), dc = Double(c % 9 - next % 9)
                    crowding[c] = crowding[c] * 0.8 + 1 / (1 + dr * dr + dc * dc)
                }
            }
            beat += 1
        }
        return dealt
    }
}
