import Foundation
import Testing
import SudokuCore
@testable import Snowdoku

/// `Game` rules that once went wrong and have no closer suite: the pad after a hint, drills found by
/// clearing notes, questions on the Smart pad, move tracking across Shuffle and a relaunch, the clock.
@MainActor @Suite(.serialized) struct GameFixesTests {
    init() {
        UserDefaults.standard.setVolatileDomain(["smartEntry": true, "autoRemoveNotes": true, "delayMistakes": true, "padLayout": "onePad",
                                                 "mistakeMode": "conflicts"], forName: UserDefaults.argumentDomain)
    }

    func game(_ level: Level = .easy1) throws -> Game { Game(try #require(PuzzleBank.random(level))) }

    func reload(_ g: Game) throws -> Game {
        Game(record: try JSONDecoder().decode(GameRecord.self, from: JSONEncoder().encode(g.record)))
    }

    /// Follows hints up to the first that places a digit, and opens that one up to its answer.
    func placementHint(_ g: Game) -> Candidate? {
        for _ in 0..<50 {
            repeat { g.requestHint() } while g.hint.map { $0.level != .answer } ?? false
            guard case .move(let m)? = g.hint?.hint else { return nil }
            if m.kind == .place { return m.items[0] }
            g.applyHint()
        }
        return nil
    }

    @Test func thePadWorksAfterAHintIsApplied() throws {
        let g = try game()
        g.tapDigit(1, from: .mainPad)
        let p = try #require(placementHint(g))
        g.applyHint()
        #expect(g.value(p.cell) == p.digit && g.selected == nil && g.armed == nil && g.lastDigit == p.digit)
        let d = p.digit % 9 + 1
        g.tapDigit(d, from: .mainPad)
        #expect(g.armed?.digit == d)
    }

    @Test func clearingNotesDoesntFindADrillsMove() async throws {
        for t in [Technique.nakedPair, .pointing, .xWing] {
            let d = try #require(DrillBank.random(for: t)), s = try #require(BruteForce.solution(d.puzzle))
            let g = Game(drill: d, solution: s)
            while g.drillTargets.isEmpty { try await Task.sleep(for: .milliseconds(5)) }
            let target = try #require(g.drillTargets.first)
            g.clearAllNotes()
            #expect(g.drillState == .searching)
            g.undo()
            for c in Set(target.eliminations.map(\.cell)) { g.selected = c; g.erase() }
            #expect(g.drillState == .searching)
            while g.canUndo { g.undo() }
            for e in target.eliminations { g.toggleNote(e.digit, at: e.cell, confirms: false) }
            #expect(g.drillState == .found)
        }
    }

    /// Smart Entry would enter it, but it isn't what the question asks for: it bounces, with the reason.
    @Test func aRightDigitThatIsntTheAnswerBounces() throws {
        var tried = 0
        for _ in 0..<120 {
            let t = [Technique.hiddenSingleBox, .hiddenSingleLine, .nakedSingle, .fullHouse].randomElement()!
            guard let d = DrillBank.random(for: t), let s = BruteForce.solution(d.puzzle), let sp = GameStore.spotlight(d, level: .area) else { continue }
            let g = Game(drill: d, solution: s, spotlight: sp)
            let answers = Set(g.spotlightTargets.flatMap(\.placements))
            guard let c = sp.cells.array.first(where: { x in g.values[x] == 0 && !answers.contains(Candidate(x, s[x]))
                && BoardRules.proves(s[x], at: x, in: g.journal) }) else { continue }
            tried += 1
            g.clearSelection()
            g.tapDigit(s[c], from: .mainPad)
            g.tapCell(c)
            #expect(g.values[c] == 0 && g.attempts == 1 && g.coach != nil && g.mistakes == 0)
        }
        #expect(tried > 0)
    }

    @Test func shuffleKeepsEveryMove() async throws {
        let g = try game()
        let empties = g.values.filter { $0 == 0 }.count
        var rng = SystemRandomNumberGenerator()
        while let c = (0..<81).first(where: { g.values[$0] == 0 }) {
            g.place(g.solution[c], at: c)
            if !g.isComplete { g.shuffle(.random(using: &rng)) }
        }
        #expect(await g.finishedMoves().count == empties)
    }

    @Test func aHintStillCountsAfterARelaunch() async throws {
        let g = try game()
        let p = try #require(placementHint(g))
        g.hint = nil
        let later = try reload(g)
        later.place(p.digit, at: p.cell)
        #expect(await later.finishedMoves().map(\.unaided) == [false])
    }

    @Test func restartForgetsDeclinedDigits() throws {
        // A few puzzles open with no digit Smart Entry can prove, so take one that has one.
        func proven(_ g: Game) -> Int? {
            (0..<81).first { g.values[$0] == 0 && BoardRules.proves(g.solution[$0], at: $0, in: g.journal) }
        }
        let g = try #require((0..<50).lazy.compactMap { _ in try? self.game() }.first { proven($0) != nil })
        let c = try #require(proven(g)), d = g.solution[c]
        g.tapDigit(d, from: .mainPad)
        g.tapCell(c)
        g.undo()
        let other = (0..<81).first { $0 != c && g.values[$0] == 0 && !Geometry.sees($0, c) }!
        g.holdDigit(g.solution[other], at: other)
        g.restart()
        #expect(try g.journal.declined.allSatisfy { $0 == 0 } && reload(g).journal.declined == g.journal.declined)
        g.tapCell(c)
        #expect(g.value(c) == d)
    }

    @Test func aDigitWithTooManyCopiesReadsAsFinished() throws {
        let g = try game()
        for c in 0..<81 where g.values[c] == 0 && g.solution[c] == 5 { g.place(5, at: c) }
        #expect(g.remaining(5) == 0)
        g.place(5, at: (0..<81).first { g.values[$0] == 0 }!)
        #expect(g.remaining(5) == 0)
    }

    /// The app coming back to the front doesn't start the clock behind a sheet or another tab.
    @Test func theClockWaitsForEverythingHoldingIt() throws {
        let g = try game()
        g.hold(.sheet)
        g.pauseClock()
        g.resumeClock()
        #expect(g.isPaused)
        g.hold(.otherTab)
        g.release(.sheet)
        #expect(g.isPaused)
        g.release(.otherTab)
        #expect(!g.isPaused)
        g.hold(.sheet)
        g.hold(.left)
        g.returnToBoard()
        #expect(!g.isPaused)
    }

    // MARK: Keyboards

    @Test func numberRowOnAnyLayout() {
        #expect(NumberKey.digit("7", shift: false, key: 7) == 7)
        #expect(NumberKey.digit("0", shift: false, key: nil) == nil)
        #expect(NumberKey.digit("&", shift: true, key: nil) == 7, "US")
        #expect(NumberKey.digit("&", shift: false, key: nil) == 1, "French")
        #expect(NumberKey.digit("1", shift: true, key: 1) == 1, "French with Shift")
        #expect(NumberKey.digit("&", shift: true, key: 6) == 6, "German")
        #expect(NumberKey.digit("£", shift: true, key: 3) == 3, "UK")
        #expect(NumberKey.digit("h", shift: false, key: nil) == nil)
    }
}
