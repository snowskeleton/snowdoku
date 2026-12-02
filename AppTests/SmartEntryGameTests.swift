import Foundation
import Testing
import SudokuCore
@testable import Snowdoku

/// "Smart Entry" as `Game` applies it: taps, drags, undo. The rule itself is tested in
/// the engine (`SmartEntryTests`). Same puzzle as the UI tests (`BoardInputTests.puzzle`).
@MainActor @Suite(.serialized) struct SmartEntryGameTests {
    static let puzzle = "530070000600195000098000060800060003400803001700020006060000280000419005000080079"

    let game: Game

    init() {
        // The argument domain wins over saved settings and is never written to disk, so these
        // don't leak into the simulator's app (and from there into the UI tests).
        UserDefaults.standard.setVolatileDomain(["smartEntry": true, "autoRemoveNotes": true, "delayMistakes": false],
                                                forName: UserDefaults.argumentDomain)
        let grid = Grid(Self.puzzle)!
        guard case .unique(let solution) = BruteForce.analyze(grid) else { fatalError("not unique") }
        game = Game(GeneratedPuzzle(puzzle: grid, solution: solution, rating: Rater.rate(grid, solution: solution)))
    }

    static func cell(_ r: Int, _ c: Int) -> Int { (r - 1) * 9 + c - 1 }

    func arm(_ d: Int, small: Bool = true) { game.armed = ArmedDigit(digit: d, small: small, kind: .grid) }

    /// A touch that slides a little without leaving the cell.
    func wobble(_ c: Int) {
        game.beginStroke(at: c, onePad: false)
        game.extendStroke(to: c)
        game.extendStroke(to: c)
        game.endStroke()
    }

    @Test func aCellsOnlyCandidateAfterFillIsProven() {
        // r5c5 can only be 5 (its row, column and box have other 5s): nothing was ever removed
        // from it, but the board proves it.
        let c = Self.cell(5, 5)
        game.fillNotes()
        #expect(game.notes[c] == Mask.bit(5))
        game.toggleNote(5, at: c)
        #expect(game.values[c] == 5)
    }

    @Test func afterUndoingAFillTheLastNoteFillsAgain() {
        let c = Self.cell(2, 3)   // 2 4 7 after Fill
        game.fillNotes()
        game.toggleNote(4, at: c)
        game.toggleNote(7, at: c)
        game.toggleNote(2, at: c)
        #expect(game.values[c] == 2)
        game.undo()
        #expect(game.values[c] == 0 && game.notes[c] == Mask.bit(2))
        game.toggleNote(2, at: c)
        #expect(game.values[c] == 2, "undo keeps what the cell was noted before")
    }

    @Test func aTapThatWobblesIsStillATap() {
        // r5c3 is box 4's only 6 after Fill. A one-cell drag used to remove it.
        let c = Self.cell(5, 3)
        game.fillNotes()
        arm(6)
        wobble(c)
        #expect(game.values[c] == 6)
    }

    @Test func aWobbleWithABigDigitArmedPlacesIt() {
        // A drag switches to notes; a tap that wobbled shouldn't.
        let c = Self.cell(1, 3)
        arm(4, small: false)
        wobble(c)
        #expect(game.values[c] == 4)
        #expect(game.armed?.small == false)
    }

    @Test func aRealDragStillNotesEveryCell() {
        arm(4)
        game.beginStroke(at: Self.cell(1, 3), onePad: false)
        game.extendStroke(to: Self.cell(1, 3))
        game.extendStroke(to: Self.cell(1, 4))
        game.endStroke()
        #expect(game.notes[Self.cell(1, 3)] == Mask.bit(4))
        #expect(game.notes[Self.cell(1, 4)] == Mask.bit(4))
    }

    @Test func aStrayNoteTakenBackProvesNothing() {
        // A 1 noted in r1c3 and taken back at once, then a drag that overshot into r3c1 and a tap
        // to clear it: neither rules a 1 out, so a 1 noted in r3c1 later is just a note.
        game.toggleNote(1, at: Self.cell(1, 3))
        game.toggleNote(1, at: Self.cell(1, 3))
        arm(1)
        game.beginStroke(at: Self.cell(4, 1), onePad: false)
        game.extendStroke(to: Self.cell(4, 1))
        game.extendStroke(to: Self.cell(3, 1))
        game.endStroke()
        #expect(game.notes[Self.cell(3, 1)] == Mask.bit(1))
        game.tapCell(Self.cell(3, 1))
        #expect(game.values[Self.cell(3, 1)] == 0 && game.notes[Self.cell(3, 1)] == 0)
        game.toggleNote(1, at: Self.cell(3, 1))
        game.toggleNote(2, at: Self.cell(9, 7))
        game.tapCell(Self.cell(3, 1))
        #expect(game.values[Self.cell(3, 1)] == 0 && game.notes[Self.cell(3, 1)] == 0)
    }

    @Test func aDigitTheBoardProvesGoesInOnTheFirstTap() {
        // r5c3 is box 4's only place for a 6: every other empty cell there sees a placed 6.
        let c = Self.cell(5, 3)
        arm(6)
        game.tapCell(c)
        #expect(game.values[c] == 6)
        #expect(game.record.firstRun?.broken == false, "no note went in first, so the opening run goes on")
    }

    @Test func aKnownButUnprovenAnswerIsJustANote() {
        // r1c3 is 4, but nothing on the board or in the notes shows it yet: no double-tap.
        let c = Self.cell(1, 3)
        arm(4)
        game.tapCell(c)
        #expect(game.values[c] == 0 && game.notes[c] == Mask.bit(4))
        game.tapCell(c)
        #expect(game.values[c] == 0 && game.notes[c] == 0)
    }

    // MARK: The smart pad (big digits that enter notes)

    @Test func theSmartPadHasNoModeSwitch() {
        #expect(game.usesSmartPad)
        game.switchEntryMode(onePad: true)
        #expect(game.padMode == .digits, "a long press doesn't switch modes")
    }

    @Test func theSmartPadTakesOutTheDigitItEntered() {
        let c = Self.cell(5, 3)   // box 4's only 6 after Fill
        game.fillNotes()
        game.selected = c
        game.tapDigit(6, small: true, kind: .auto)
        #expect(game.values[c] == 6)
        game.tapDigit(6, small: true, kind: .auto)
        #expect(game.values[c] == 0 && game.notes[c] & Mask.bit(6) == 0, "the same key takes it back out, note and all")
        game.tapDigit(6, small: true, kind: .auto)
        #expect(game.values[c] == 0 && game.notes[c] & Mask.bit(6) != 0, "then the key only notes it")
        game.tapDigit(6, small: true, kind: .auto)
        #expect(game.values[c] == 6, "and the next press enters it again")
    }

    @Test func anotherDigitOnAFilledCellIsRefused() {
        let c = Self.cell(5, 3)
        game.selected = c
        game.tapDigit(6, small: true, kind: .auto)
        let refusals = game.refusals
        game.tapDigit(3, small: true, kind: .auto)
        #expect(game.values[c] == 6 && game.refusals == refusals + 1)
    }

    @Test func autoNotesHaveOneNoteMode() {
        #expect(PadMode.shown(.auto) == [.digits, .centerNotes])
        #expect(PadMode.shown(.manual) == PadMode.allCases)
        #expect(PadMode.notes.noteKind(.auto) == .auto && PadMode.centerNotes.noteKind(.auto) == .auto)
        #expect(PadMode.notes.noteKind(.manual) == .grid && PadMode.centerNotes.noteKind(.manual) == .center)
        #expect(PadMode.notes.shown(.auto) == .centerNotes)
        #expect(PadMode.notes.next(.auto) == .digits && PadMode.digits.next(.auto) == .centerNotes)
    }
}
