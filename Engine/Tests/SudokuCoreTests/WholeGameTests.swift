import Foundation
import Testing
@testable import SudokuCore

/// Whole games, a few puzzles a level: whatever the player does, the planner's next move
/// (`GuidedSolve`, for hints and Guide Me) gets them to the end, and is always something to do on
/// the board they see.
@Suite struct WholeGameTests {
    enum Style: CaseIterable {
        /// Presses Apply on every hint, or does each move by hand.
        case apply, byHand
        /// Does half of every move.
        case half
        /// Writes every pair and plays every single they see, and asks when stuck.
        case whenStuck
        /// Now and then does something of their own instead.
        case strays, fills
    }

    struct Failure: Error, CustomStringConvertible { var description: String }

    @Test(arguments: Style.allCases) func everyGameIsFinished(_ style: Style) throws {
        let puzzles = try GuidedSolveTests.sample(upTo: .master3)
        let failures = Mutexed<[String]>([]), runs = Mutexed<[Difficulty: [Int]]>([:])
        DispatchQueue.concurrentPerform(iterations: puzzles.count) { i in
            do {
                let run = try Self.play(puzzles[i], style, seed: UInt64(i))
                runs.with { $0[puzzles[i].level.tier, default: []].append(run) }
            } catch { failures.with { $0.append("\(puzzles[i].puzzle.string) \(puzzles[i].level.name): \(error)") } }
        }
        let bad = failures.with { $0 }
        #expect(bad.isEmpty, "\(bad.count) of \(puzzles.count): \(bad.prefix(3).joined(separator: "\n"))")
        // Notes come in as they're needed, never a whole board of them at once.
        if style == .byHand {
            for (tier, r) in runs.with({ $0 }) { #expect(r.reduce(0, +) <= 32 * r.count, "\(tier): \(r) notes in a row") }
        }
    }

    /// Plays to the end. Returns the longest run of notes with nothing between them.
    static func play(_ b: BankedPuzzle, _ style: Style, seed: UInt64) throws -> Int {
        var p = GuidedSolveTests.Player(b.puzzle, solution: BruteForce.solution(b.puzzle)!), rng = SplitMix64(seed: seed)
        var run = 0, longest = 0, moves = 0
        while p.journal.values.contains(0) {
            moves += 1
            guard moves < 2000 else { throw Failure(description: "no end") }
            switch style {
            case .whenStuck: p.playPairs()
            case .strays where moves % 4 == 0 && moves < 300: p.stray(&rng)
            case .fills where moves == 12: p.run(.fillAll(kind: .grid))
            default: break
            }
            guard p.journal.values.contains(0) else { break }
            guard let m = p.next(level: b.rating.techniqueLevel) else { throw Failure(description: "no move") }
            for x in m.items {
                let on = p.journal.notes[x.cell] & Mask.bit(x.digit) != 0, right = p.solution[x.cell] == x.digit
                let ok = switch m.kind {
                case .place: right
                case .clear: !right
                case .addNotes: !on && p.journal.values[x.cell] == 0
                case .removeNotes: on && !right
                }
                if !ok { throw Failure(description: "\(m.kind) \(x): \(m.text)") }
            }
            if m.title == "Missing note", p.journal.ruledOut[m.items[0].cell] & Mask.bit(m.digit) == 0 {
                throw Failure(description: "blames a note never crossed out: \(m.items)")
            }
            run = m.kind == .addNotes ? run + m.items.count : 0
            longest = max(longest, run)
            let before = p.journal.board
            switch style {
            case .apply: p.apply(m)
            case .half where m.items.count > 1: p.follow(m, Array(m.items.shuffled(using: &rng).prefix(m.items.count / 2)))
            default: p.follow(m, m.items)
            }
            if p.journal.board == before { throw Failure(description: "changes nothing: \(m.title): \(m.text)") }
            // An easy puzzle never needs the whole board noted (near the end, a few pairs are everything).
            if style == .byHand, b.level <= .easy3, p.journal.values.count(where: { $0 == 0 }) > 20, p.hasFullNotes {
                throw Failure(description: "every candidate noted")
            }
        }
        if p.journal.values != p.solution.cells { throw Failure(description: "wrong end") }
        return longest
    }

    @Test func hintsReadWellAtEveryLevel() throws {
        for b in try GuidedSolveTests.sample(upTo: .master3) {
            var p = GuidedSolveTests.Player(b.puzzle, solution: BruteForce.solution(b.puzzle)!)
            while let m = p.next(level: b.rating.techniqueLevel) {
                for l in HintLevel.allCases {
                    let t = m.hintText(l)
                    #expect((t.hasSuffix(".") || t == m.scan && t.hasSuffix("?")) && !t.contains("  ") && !t.contains("..") && !t.contains(" ."), "\(m.title): \(t)")
                }
                // Until the answer, a hint doesn't give the digit away.
                if m.title == "Single" { #expect(!m.hintText(.pattern).contains(" \(m.digit) ")) }
                p.follow(m, m.items)
            }
        }
    }
}

extension GuidedSolveTests.Player {
    mutating func toggle(_ x: Candidate, _ on: Bool, asked: [Candidate] = []) {
        guard journal.values[x.cell] == 0, (journal.notes[x.cell] & Mask.bit(x.digit) != 0) != on else { return }
        run(.toggleNote(digit: x.digit, cell: x.cell, kind: .grid, confirms: false), asked: asked)
    }

    var hasFullNotes: Bool {
        let r = reading
        return (0..<81).allSatisfy { r.candidates[$0] & ~journal.notes[$0] == 0 }
    }

    /// Does `items` of `m`, a tap each.
    mutating func follow(_ m: GuideMove, _ items: [Candidate]) {
        for x in items {
            switch m.kind {
            case .place, .clear: run(.place(digit: x.digit, cell: x.cell))
            case .addNotes: toggle(x, true)
            case .removeNotes: toggle(x, false, asked: m.items)
            }
        }
    }

    /// The hint panel's Apply.
    mutating func apply(_ m: GuideMove) {
        var e = BoardEdit(journal, autoRemoveNotes: true)
        e.apply(m, style: .grid)
        if !e.changes.isEmpty { journal.append(Action(source: .hint, command: .hint, changes: e.changes), at: 0) }
    }

    /// Plays every single and writes every pair the board shows, until there are none.
    mutating func playPairs() {
        again: while journal.values.contains(0) {
            let r = reading
            for d in 1...9 {
                for h in 0..<27 {
                    let s = r.spots(d, in: h)
                    if s.count == 1 { run(.place(digit: d, cell: s[0])); continue again }
                    if h >= 18, s.count == 2, s.contains(where: { !r.noted(d, $0) }) {
                        for c in s { toggle(Candidate(c, d), true) }
                        continue again
                    }
                }
            }
            return
        }
    }

    /// Something a person does on their own: the right digit, a wrong one, a cell's whole list, a
    /// row's or box's pair, half a pair, or an erased note.
    mutating func stray(_ rng: inout SplitMix64) {
        let values = journal.values, open = (0..<81).filter { values[$0] == 0 }
        let c = open.randomElement(using: &rng)!, free = Mask.digits(BoardRules.candidates(at: c, values))
        let pairs = (0..<27).flatMap { h in (1...9).map { d in cands(Geometry.houses[h].filter { values[$0] == 0 && BoardRules.candidates(at: $0, values) & Mask.bit(d) != 0 }, d) } }
            .filter { $0.count == 2 }
        switch Int.random(in: 0..<6, using: &rng) {
        case 0: run(.place(digit: solution[c], cell: c))
        case 1: run(.place(digit: free.randomElement(using: &rng)!, cell: c))
        case 2: for d in free { toggle(Candidate(c, d), true) }
        case 3: for x in pairs.randomElement(using: &rng) ?? [] { toggle(x, true) }
        case 4: if let x = pairs.randomElement(using: &rng)?.randomElement(using: &rng) { toggle(x, true) }
        default: for d in Mask.digits(journal.notes[c]).prefix(1) { toggle(Candidate(c, d), false) }
        }
    }
}

final class Mutexed<T>: @unchecked Sendable {
    private let lock = NSLock()
    private var value: T
    init(_ v: T) { value = v }
    func with<R>(_ f: (inout T) -> R) -> R { lock.lock(); defer { lock.unlock() }; return f(&value) }
}
