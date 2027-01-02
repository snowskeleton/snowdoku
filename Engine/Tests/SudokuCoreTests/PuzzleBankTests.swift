import Dispatch
import Foundation
import Testing
@testable import SudokuCore

@Suite struct PuzzleBankTests {
    @Test func lineRoundTrips() throws {
        var rng = SplitMix64(seed: 21)
        for _ in 0..<10 {
            let (p, s) = Generator.makePuzzle(using: &rng)
            let b = BankedPuzzle(puzzle: p, rating: Rater.rate(p, solution: s))
            #expect(BankedPuzzle(line: Substring(b.line)) == b)
        }
        #expect(BankedPuzzle(line: "not a puzzle") == nil)
    }

    /// Added givens come from the solution and leave the level and the hardest technique alone.
    @Test func fittingGivensKeepsTheLevel() throws {
        var rng = SplitMix64(seed: 31)
        var fitted = 0
        for _ in 0..<60 {
            let (p, s) = Generator.makePuzzle(using: &rng)
            let made = GeneratedPuzzle(puzzle: p, solution: s, rating: Rater.rate(p, solution: s))
            guard made.rating.level < .impossible else { continue }
            guard let f = Generator.fitGivens(made, using: &rng) else { continue }
            fitted += 1
            #expect(f.rating.difficulty.givens.contains(f.puzzle.givenCount))
            #expect(f.rating == Rater.rate(f.puzzle) && f.rating.level == made.rating.level)
            #expect(f.rating.hardest == made.rating.hardest)
            #expect((0..<81).allSatisfy { f.puzzle[$0] == p[$0] || (p[$0] == 0 && f.puzzle[$0] == s[$0]) })
        }
        #expect(fitted > 30)
    }

    @Test func generatedPuzzlesFitTheirTier() throws {
        var rng = SplitMix64(seed: 32)
        for d in [Difficulty.beginner, .easy, .medium, .hard, .expert, .master] {
            let p = try #require(Generator.generate(difficulty: d, using: &rng))
            #expect(p.rating.difficulty == d && d.givens.contains(p.puzzle.givenCount), "\(d.name)")
        }
        let practice = try #require(Generator.generate(requiring: .xWing, using: &rng))
        #expect(practice.rating.counts[.xWing] != nil && practice.rating.difficulty.givens.contains(practice.puzzle.givenCount))
    }

    @Test func dailyPickIsDeterministic() throws {
        var rng = SplitMix64(seed: 5)
        let pool = (0..<5).map { _ in
            let (p, s) = Generator.makePuzzle(using: &rng)
            return BankedPuzzle(puzzle: p, rating: Rater.rate(p, solution: s))
        }
        let a = try #require(Daily.pick(from: pool, seed: 123))
        #expect(Daily.pick(from: pool, seed: 123) == a)
        #expect(a.solution.isComplete && a.solution.isConsistent)
        #expect(BruteForce.hasUniqueSolution(a.puzzle))
    }

    /// The index serves exactly what parsing the whole bank gives: the same puzzles of each level in
    /// the same order, and the same dailies.
    @Test func indexMatchesTheParsedBank() throws {
        let url = URL(filePath: #filePath).deletingLastPathComponent()
            .appending(path: "../../../App/Resources/Puzzles.tsv").standardized
        let data = try Data(contentsOf: url)
        let bank = BankedPuzzle.parse(String(decoding: data, as: UTF8.self))
        let index = BankIndex(data: data)
        let byLevel = Dictionary(grouping: bank, by: \.level)
        for l in Level.allCases {
            let parsed = byLevel[l] ?? []
            #expect(index.count(l) == parsed.count, "\(l.name)")
            for (n, b) in parsed.enumerated() where index.puzzle(l, n) != b {
                Issue.record("\(l.name) #\(n) differs"); break
            }
        }
        let tiers = Dictionary(grouping: bank, by: \.difficulty)
        for d in Difficulty.allCases {
            #expect(index.count(d) == tiers[d]?.count ?? 0)
            for day in 1...40 {
                let seed = UInt64(day) &* 0x9E37_79B9_7F4A_7C15
                #expect(index.daily(d, seed: seed) == Daily.pick(from: tiers[d] ?? [], difficulty: d, seed: seed), "\(d.name) day \(day)")
            }
        }
    }

    @Test func indexSkipsMalformedLines() throws {
        var rng = SplitMix64(seed: 8)
        let (p, s) = Generator.makePuzzle(using: &rng)
        let b = BankedPuzzle(puzzle: p, rating: Rater.rate(p, solution: s))
        let text = "not a puzzle\n\n\(b.line)\nx\ty\tz\t1\ta\tmedium1\n\(b.line)"
        let index = BankIndex(data: Data(text.utf8))
        #expect(index.count(b.level) == 2)
        #expect(index.puzzle(b.level, 0) == b)
        #expect(index.puzzle(b.level, 1) == b)
        #expect(index.puzzle(b.level, 2) == nil)
    }

    /// The bank was rated with an older engine: make sure its stored ratings (and so its tiers
    /// and the dailies drawn from them) still match what the engine says now.
    @Test func bundledRatingsStillMatch() throws {
        let url = URL(filePath: #filePath).deletingLastPathComponent()
            .appending(path: "../../../App/Resources/Puzzles.tsv").standardized
        let bank = BankedPuzzle.parse(try String(contentsOf: url, encoding: .utf8))
        let tiers = Dictionary(grouping: bank, by: \.difficulty).mapValues(\.count)
        let levels = Dictionary(grouping: bank, by: \.level).mapValues(\.count)
        for d in Difficulty.allCases {
            #expect((tiers[d] ?? 0) >= 500, "\(d.name) has \(tiers[d] ?? 0) puzzles")
        }
        for l in Level.allCases {
            #expect((levels[l] ?? 0) > 0, "\(l.name) has no puzzles")
            // Dailies draw from the first `Daily.poolSize` puzzles of each level, so a level must
            // never shrink below it.
            #expect((levels[l] ?? 0) >= Daily.poolSize[l] ?? 0, "\(l.name) is smaller than its daily pool")
        }
        let misfits = bank.filter { !$0.difficulty.givens.contains($0.puzzle.givenCount) }
        #expect(misfits.isEmpty, "\(misfits.count) puzzles have too few or too many givens for their tier; run `sudokugen bank-fit`")
        let mismatches = Locked<[String]>([])
        DispatchQueue.concurrentPerform(iterations: bank.count) { i in
            let b = bank[i]
            let now = Rater.rate(b.puzzle)
            if now != b.rating {
                mismatches.with { $0.append("\(b.puzzle.string): \(b.rating.hardest.rawValue) → \(now?.hardest.rawValue ?? "invalid")") }
            }
        }
        let bad = mismatches.with { $0 }
        #expect(bad.isEmpty, "\(bad.count) ratings changed; re-rate with `sudokugen bank App/Resources/Puzzles.tsv`: \(bad.prefix(5).joined(separator: "\n"))")
    }
}

private final class Locked<T>: @unchecked Sendable {
    private let lock = NSLock()
    private var value: T
    init(_ v: T) { value = v }
    func with<R>(_ f: (inout T) -> R) -> R { lock.lock(); defer { lock.unlock() }; return f(&value) }
}
