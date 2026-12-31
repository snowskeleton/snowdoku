import SudokuCore
import SwiftUI

/// Numbers arriving on the board one after another, each in a bubble that pops (`DealView` draws
/// it): a new game's givens, or the candidates Fill adds. Only a look: the board
/// is complete from the start. It can't be skipped (the board and keys take no input until it's
/// done, and the clock waits), but Settings → Appearance turns it off.
struct Deal: Identifiable, Equatable {
    enum Kind { case givens, notes }

    let id = UUID()
    let kind: Kind
    /// The numbers, in the order they arrive.
    let order: [Candidate]
    /// The beat each of them arrives on.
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

    /// The longest a fill may take, in seconds, down to the last pop. A board has a couple of
    /// hundred candidates, so as many arrive on each beat as that takes; the beat stays the same.
    static let notesLimit = 4.0

    init(_ kind: Kind, _ numbers: [Candidate], interval: Double = Prefs.dealInterval / 1000) {
        var rng = SystemRandomNumberGenerator()
        let most = switch kind {
        case .givens: numbers.count
        case .notes: max(Int((Self.notesLimit - DealBubble.duration) / interval) + 1, 1)
        }
        let dealt = Self.spread(numbers, beats: most, using: &rng)
        self.kind = kind
        order = dealt.map(\.number)
        beats = dealt.map(\.beat)
        self.interval = interval
    }

    /// A new board stays empty this long first, while the page slides in.
    private var leadIn: Double { kind == .givens ? 0.35 : 0 }

    /// When the bubble of the `i`th number starts to grow, in seconds from the start of the deal.
    func launch(_ i: Int) -> Double { leadIn + Double(beats[i]) * interval }

    /// Everything has landed and every bubble has popped.
    var duration: Double { leadIn + Double(beats.last ?? 0) * interval + DealBubble.duration }

    /// The numbers shuffled so they come in evenly all over the board: each next one is the best of a
    /// few picked at random, the one farthest from those before it, the latest counting most. So a
    /// digit on the left tends to be followed by one on the right, but never in a fixed pattern.
    /// They come in at most `beats` beats, as few on each as that takes. A beat has no two from one
    /// box, unless some box has more than there are beats. Boxes fill at the same pace, so they're
    /// all done together.
    static func spread(_ numbers: [Candidate], beats: Int, choices: Int = 5,
                       using rng: inout some RandomNumberGenerator) -> [(number: Candidate, beat: Int)] {
        var left = numbers.shuffled(using: &rng)
        var dealt: [(number: Candidate, beat: Int)] = []
        // How crowded each cell is by the numbers already out; older ones fade from it.
        var crowding = Array(repeating: 0.0, count: 81)
        // How many each box still has to come.
        var waiting = Array(repeating: 0, count: 9)
        for n in left { waiting[GlassHighlights.box(of: n.cell)] += 1 }
        let total = waiting
        func ceiling(_ n: Int, _ parts: Int) -> Int { (n + parts - 1) / parts }
        /// The most a beat takes, and the most it takes from one box.
        let perBeat = max(ceiling(left.count, beats), 1), perBox = max(ceiling(waiting.max()!, beats), 1)
        var beat = 0
        while !left.isEmpty {
            let beatsLeft = max(ceiling(left.count, perBeat), ceiling(waiting.max()!, perBox))
            var taken = Array(repeating: 0, count: 9)
            for _ in 0..<perBeat {
                let open = (0..<9).filter { waiting[$0] > 0 && taken[$0] < perBox }
                guard !open.isEmpty else { break }
                // First the boxes with more to come than the later beats can take, then those
                // furthest behind.
                let due = open.filter { waiting[$0] > perBox * (beatsLeft - 1) }
                let share = { (box: Int) in Double(waiting[box]) / Double(total[box]) }
                let behind = open.map(share).max()! - 0.05
                let from = due.isEmpty ? open.filter { share($0) >= behind } : due
                // `left` is in random order, so its first few are a random sample.
                let sample = left.indices.lazy.filter { from.contains(GlassHighlights.box(of: left[$0].cell)) }.prefix(choices)
                let best = sample.min { crowding[left[$0].cell] < crowding[left[$1].cell] }!
                let next = left.remove(at: best), box = GlassHighlights.box(of: next.cell)
                dealt.append((next, beat))
                waiting[box] -= 1
                taken[box] += 1
                left.shuffle(using: &rng)
                for c in 0..<81 {
                    let dr = Double(c / 9 - next.cell / 9), dc = Double(c % 9 - next.cell % 9)
                    crowding[c] = crowding[c] * 0.8 + 1 / (1 + dr * dr + dc * dc)
                }
            }
            beat += 1
        }
        return dealt
    }
}
