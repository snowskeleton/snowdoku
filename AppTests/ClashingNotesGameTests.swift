import Foundation
import Testing
import SudokuCore
@testable import Snowdoku

/// Notes that break a rule (their digit is already placed among the cell's peers): drags and
/// multi-selections skip them ("Skip notes that break a rule"), and the board draws them red. The
/// rule itself is tested in the engine (`JournalTests`). Same puzzle as the UI tests (`BoardInputTests.puzzle`).
@MainActor @Suite(.serialized) struct ClashingNotesGameTests {
    static let puzzle = "530070000600195000098000060800060003400803001700020006060000280000419005000080079"
    static func cell(_ r: Int, _ c: Int) -> Int { (r - 1) * 9 + c - 1 }
    /// 5s: r3c1 shares box 1 with r1c1, r3c4 box 2 with r2c6, r3c9 column 9 with r8c9; r3c7 is free.
    static let row3 = [cell(3, 1), cell(3, 4), cell(3, 7), cell(3, 9)]

    func game(skips: Bool, smartEntry: Bool = true, autoRemove: Bool = true) -> Game {
        UserDefaults.standard.setVolatileDomain(["smartEntry": smartEntry, "smartEntrySkipsClashes": skips, "delayMistakes": false,
                                                 "autoRemoveNotes": autoRemove],
                                                forName: UserDefaults.argumentDomain)
        let grid = Grid(Self.puzzle)!
        guard case .unique(let solution) = BruteForce.analyze(grid) else { fatalError("not unique") }
        return Game(GeneratedPuzzle(puzzle: grid, solution: solution, rating: Rater.rate(grid, solution: solution)))
    }

    func drag(_ g: Game, _ cells: [Int]) {
        g.beginStroke(at: cells[0], onePad: false)
        for c in cells.dropFirst() { g.extendStroke(to: c) }
        g.endStroke()
    }

    func noted(_ g: Game) -> [Bool] { Self.row3.map { g.notes[$0] & Mask.bit(5) != 0 } }

    @Test func aDragSkipsCellsWhereTheNoteClashes() {
        let g = game(skips: true)
        g.armed = ArmedDigit(digit: 5, small: true, kind: .grid)
        drag(g, Self.row3)   // starts on a clash
        #expect(noted(g) == [false, false, true, false])
        g.undo()
        #expect(g.notes.allSatisfy { $0 == 0 } && !g.canUndo, "one move, and nothing amended an older one")
    }

    @Test func aMultiSelectionSkipsThemAndThePadTogglesTheRest() {
        let g = game(skips: true)
        drag(g, Self.row3)
        g.tapDigit(5, small: true)
        #expect(noted(g) == [false, false, true, false])
        g.tapDigit(5, small: true)
        #expect(noted(g) == [false, false, false, false], "every cell that may have it has it, so the next press removes")
    }

    @Test func withTheOptionOffEveryCellGetsIt() {
        let g = game(skips: false)
        g.armed = ArmedDigit(digit: 5, small: true, kind: .grid)
        drag(g, Self.row3)
        #expect(noted(g) == [true, true, true, true])
    }

    @Test func itSkipsWithoutSmartEntryToo() {
        let g = game(skips: true, smartEntry: false)
        g.armed = ArmedDigit(digit: 5, small: true, kind: .grid)
        drag(g, Self.row3)
        #expect(noted(g) == [false, false, true, false])
    }

    @Test func clashingNotesAreMarkedAndFollowTheBoard() {
        // Without auto-remove, so placing a 4 above leaves the 4 noted below it.
        let g = game(skips: false, smartEntry: false, autoRemove: false)
        g.toggleNote(4, at: Self.cell(3, 7))
        g.toggleNote(5, at: Self.cell(3, 7))
        func marked(_ show: Bool = true, _ mode: MistakeMode = .conflicts) -> DigitMask {
            BoardContext(game: g, mistakeMode: mode, showNoteMistakes: show, highlightSame: true, highlightPeers: true).clashingNotes[Self.cell(3, 7)]
        }
        #expect(marked() == 0)
        g.selected = Self.cell(1, 7)
        g.tapDigit(4, small: false)
        #expect(g.values[Self.cell(1, 7)] == 4)
        #expect(marked() == Mask.bit(4), "the 4 noted below it now breaks a rule")
        #expect(marked(false) == 0 && marked(true, .off) == 0)
        g.undo()
        #expect(marked() == 0)
    }
}
