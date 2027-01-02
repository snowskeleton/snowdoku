import Foundation
import Testing
@testable import SudokuCore

@Suite struct LevelTests {
    @Test func everyTechniqueHasOneLevel() {
        let listed = Level.allCases.flatMap(\.newTechniques)
        #expect(listed.count == Set(listed).count)
        #expect(Set(listed) == Set(Technique.allCases))
        #expect(Level.impossible.techniques == Set(Technique.allCases))
        #expect(HumanSolver.allStrategies.count == Technique.allCases.count - 1, "every technique but trial and error has a strategy")
        #expect(Set(HumanSolver.allStrategies.map(\.technique)).count == HumanSolver.allStrategies.count)
    }

    @Test func tiersAndNames() {
        #expect(Level.levels(in: .hard).count == 3 && Level.levels(in: .expert).count == 4 && Level.levels(in: .master).count == 3)
        for (d, l) in [(Difficulty.beginner, Level.beginner), (.easy, .easy), (.impossible, .impossible)] {
            #expect(Level.levels(in: d) == [l] && l.name == d.name, "a tier's only level has no number")
        }
        #expect(Level.medium3.name == "Medium 3" && Level.impossible.name == "Impossible")
        #expect(Set(Daily.poolSize.keys) == Set(Level.allCases.filter { $0 != .impossible }))
        #expect(Technique.krakenFish.difficulty == .impossible && Technique.mutantFish.difficulty == .impossible)
        #expect(Technique.remotePair.level == .hard1 && Technique.finnedXWing.level == .medium1)
        #expect(Technique.nakedTriple.level == .medium3 && Technique.hiddenTriple.level == .medium3 && Technique.hiddenPair.level == .easy)
    }

    /// HoDoKu's default solver leaves out Kraken, Mutant and Franken Jellyfish and Death Blossom, and
    /// so do we below Impossible: no puzzle rated Master or easier needs them.
    @Test func hodokuSkippedTechniquesAreImpossibleOnly() throws {
        for t in [Technique.krakenFish, .mutantFish, .deathBlossom] { #expect(t.level == .impossible, "\(t.name)") }
        #expect(Technique.frankenFish.level == .master3)
        // (Franken Fish stops at Swordfish size, `GeneralFish`, so there is no Franken Jellyfish.)
        let url = URL(filePath: #filePath).deletingLastPathComponent()
            .appending(path: "../../../App/Resources/Puzzles.tsv").standardized
        let bank = BankedPuzzle.parse(try String(contentsOf: url, encoding: .utf8))
        for p in bank where p.level < .impossible {
            #expect(p.rating.counts.keys.allSatisfy { $0.level < .impossible }, "\(p.puzzle)")
        }
    }

    /// Every raw value an older build wrote still reads, as the level its puzzles belong to now, and a
    /// level that lives on keeps the one it had.
    @Test func oldRawValuesStillDecode() throws {
        let old: [(String, Level)] = [
            ("beginner1", .beginner), ("beginner2", .beginner), ("beginner3", .easy), ("easy1", .easy), ("easy2", .easy), ("easy3", .medium3),
            ("medium1", .medium1), ("medium2", .medium1), ("medium3", .medium2), ("medium4", .medium3),
            ("hard1", .hard1), ("hard2", .hard1), ("hard3", .hard2), ("hard4", .hard3),
            ("expert1", .expert1), ("master3", .master3), ("extreme", .impossible), ("impossible", .impossible),
        ]
        for (raw, level) in old {
            #expect(try JSONDecoder().decode([Level].self, from: Data("[\"\(raw)\"]".utf8)) == [level], "\(raw)")
        }
        for l in Level.allCases {
            #expect(try JSONDecoder().decode([Level].self, from: JSONEncoder().encode([l])) == [l])
            #expect(Level(named: l.name) == l)
        }
        #expect(Level(stored: "easy9") == nil && Level(named: "medium3") == .medium3)
    }

    /// A plain X-Wing is found before a finned one, even though both are Medium 1.
    @Test func xWingBeforeFinnedXWing() {
        let order = HumanSolver.allStrategies.map(\.technique)
        #expect(order.firstIndex(of: .xWing)! < order.firstIndex(of: .finnedXWing)!)
        #expect(order.firstIndex(of: .nakedQuad)! < order.firstIndex(of: .skyscraper)!)
    }

    /// The rated level is the smallest level whose techniques solve the puzzle: the level below
    /// gets stuck, the level itself solves it.
    @Test func levelIsTheSmallestSolvingSet() {
        var rng = SplitMix64(seed: 17)
        var checked = 0
        for _ in 0..<40 {
            let (p, s) = Generator.makePuzzle(using: &rng)
            let r = Rater.rate(p, solution: s)
            let l = r.techniqueLevel
            guard l != .impossible else { continue }
            let only = { (l: Level) in HumanSolver(allowing: l.techniques).solve(Board(p), limit: l) }
            #expect(only(l).solved, "\(p.string) at \(l.name)")
            if l > .beginner, let below = Level.allCases.last(where: { $0 < l }) {
                #expect(!only(below).solved, "\(p.string) solves at \(below.name) but rated \(l.name)")
            }
            checked += 1
        }
        #expect(checked > 30)
    }

    /// Hints stay within the puzzle's level: the solver at that level never escalates on its own
    /// solve path.
    @Test func hintsStayWithinTheLevel() throws {
        var rng = SplitMix64(seed: 23)
        for _ in 0..<10 {
            let (p, s) = Generator.makePuzzle(using: &rng)
            let r = Rater.rate(p, solution: s)
            var values = p.cells
            for step in HumanSolver().solve(Board(p), solution: s).steps {
                for c in step.placements { values[c.cell] = UInt8(c.digit) }
                guard values.contains(0) else { break }
                if case .step(let h, _) = HintEngine.hint(values: values, notes: nil, givens: Board(p).givens,
                                                          solution: s, level: r.techniqueLevel) {
                    #expect(h.level <= r.techniqueLevel || h.technique == .bruteForce)
                }
            }
        }
    }

    @Test func bumpedPuzzlesLandOnTheNextTiersFirstLevel() {
        let r = Rating(hardest: .xWing, techniqueLevel: .medium1, totalScore: 5000, counts: [.xWing: 1], stepCount: 1)
        #expect(r.isBumped && r.level == .hard1 && r.difficulty == .hard)
        let m = Rating(hardest: .alsXZ, techniqueLevel: .master2, totalScore: 50000, counts: [.alsXZ: 1], stepCount: 1)
        #expect(!m.isBumped && m.level == .master2)
    }
}

@Suite struct DailyLevelTests {
    /// A tier's dailies come from all its levels, about equally often, whatever their pool sizes.
    @Test func dailiesSpreadOverTheLevels() throws {
        var rng = SplitMix64(seed: 4)
        var tier: [BankedPuzzle] = []
        // Medium 1 gets far more puzzles than the other levels.
        for (l, n) in [(Level.medium1, 30), (.medium2, 3), (.medium3, 3)] {
            while tier.filter({ $0.level == l }).count < n {
                let (p, s) = Generator.makePuzzle(using: &rng)
                if let r = Rater.rate(p, solution: s, ifIn: l) { tier.append(BankedPuzzle(puzzle: p, rating: r)) }
            }
        }
        var seen: [Level: Int] = [:]
        for day in 1...400 {
            let p = try #require(Daily.pick(from: tier, difficulty: .medium, seed: UInt64(day) &* 0x9E37_79B9_7F4A_7C15))
            #expect(Daily.pick(from: tier, difficulty: .medium, seed: UInt64(day) &* 0x9E37_79B9_7F4A_7C15) == p)
            seen[p.rating.level, default: 0] += 1
        }
        for l in Level.levels(in: .medium) { #expect((90...180).contains(seen[l] ?? 0), "\(l.name): \(seen[l] ?? 0)") }
    }
}
