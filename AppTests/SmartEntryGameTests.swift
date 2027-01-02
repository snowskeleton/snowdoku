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

    @Test func undoingASmartDigitDeclinesItButKeepsTheEliminations() {
        let c = Self.cell(2, 3)   // 2 4 7 after Fill
        game.fillNotes()
        game.toggleNote(4, at: c)
        game.toggleNote(7, at: c)
        game.toggleNote(2, at: c)
        #expect(game.values[c] == 2)
        game.undo()
        #expect(game.values[c] == 0 && game.notes[c] == Mask.bit(2))
        game.toggleNote(2, at: c)
        #expect(game.values[c] == 0 && game.notes[c] == 0, "the Undo key declines it: the press only toggles the note")
        game.toggleNote(2, at: c)
        game.toggleNote(2, at: c)
        #expect(game.values[c] == 2, "undo keeps what the cell was noted before, so a fresh note proves it again")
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
        arm(2)
        game.beginStroke(at: Self.cell(1, 3), onePad: false)
        game.extendStroke(to: Self.cell(1, 3))
        game.extendStroke(to: Self.cell(1, 4))
        game.endStroke()
        #expect(game.notes[Self.cell(1, 3)] == Mask.bit(2))
        #expect(game.notes[Self.cell(1, 4)] == Mask.bit(2))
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
        #expect(game.record.firstRun?.broken == false)
    }

    @Test func notesDontEndTheOpeningRun() {
        game.fillNotes()
        arm(8, small: false)
        let missing = (0..<81).filter { game.solution[$0] == 8 && game.values[$0] == 0 }
        for c in missing {
            #expect(game.digitFirst == nil)
            game.toggleNote(2, at: Self.cell(1, 3))
            game.tapCell(c)
        }
        #expect(game.digitFirst == 8)
    }

    @Test func anotherDigitEndsTheOpeningRun() {
        for d in [5, 8] {
            arm(d, small: false)
            for c in (0..<81) where game.solution[c] == d && game.values[c] == 0 {
                game.tapCell(c)
                if d == 5 { break }
            }
        }
        #expect(game.digitFirst == nil)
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

    @Test func aDragTakenBackAndAnUnnotedDigitProveNothing() {
        // A real game's box 9 (r7c7 2, r8 6 3 9, r9c9 1): a 4 can only go in r7c8 or r9c8, since
        // r7c9 and r9c7 see given 4s. A drag noted 4s in r9c8 and r7c8, a drag back took them out,
        // and a tap on r9c8 entered the 4 as if the player had ruled it out of r7c8.
        let grid = Grid("001000400009703000000002085010400760803050004000007000000030200000000639002000001")!
        guard case .unique(let solution) = BruteForce.analyze(grid) else { fatalError("not unique") }
        let game = Game(GeneratedPuzzle(puzzle: grid, solution: solution, rating: Rater.rate(grid, solution: solution)))
        let (r9c8, r7c8) = (Self.cell(9, 8), Self.cell(7, 8))
        game.armed = ArmedDigit(digit: 4, small: true, kind: .grid)
        for _ in 0..<2 {
            game.beginStroke(at: r9c8, onePad: false)
            game.extendStroke(to: Self.cell(8, 8))
            game.extendStroke(to: r7c8)
            game.endStroke()
        }
        #expect(game.notes[r9c8] == 0 && game.notes[r7c8] == 0)
        #expect(game.journal.ruledOut[r7c8] == 0, "the second drag took the first one back")
        game.tapCell(r9c8)
        #expect(game.values[r9c8] == 0 && game.notes[r9c8] == Mask.bit(4), "nothing forces it: just a note")
        game.tapCell(r9c8)
        #expect(game.values[r9c8] == 0 && game.notes[r9c8] == 0)
    }

    @Test func anUnnotedDigitIgnoresTheNotesTheyRuledOut() {
        // r1c3 could be 1, 2 or 4 from the board. The player rules 4 out of the rest of box 1
        // (r3c1 sees r5c1's 4): with the 4 noted in r1c3, their eliminations prove it there;
        // without the note, only the board counts.
        let r1c3 = Self.cell(1, 3)
        game.fillNotes()
        game.toggleNote(4, at: r1c3)
        #expect(game.notes[r1c3] & Mask.bit(4) == 0)
        // A drag (which never enters a digit) takes the 4s out of r2c2 and r2c3.
        arm(4)
        game.beginStroke(at: Self.cell(2, 2), onePad: false)
        game.extendStroke(to: Self.cell(2, 3))
        game.endStroke()
        #expect(game.notes[Self.cell(2, 2)] & Mask.bit(4) == 0 && game.notes[Self.cell(2, 3)] & Mask.bit(4) == 0)
        game.toggleNote(2, at: Self.cell(9, 7))   // so the next press isn't a stray taken back
        game.toggleNote(4, at: r1c3)
        #expect(game.values[r1c3] == 0 && game.notes[r1c3] & Mask.bit(4) != 0, "not noted: only the board counts")
        game.toggleNote(4, at: r1c3)
        #expect(game.values[r1c3] == 4, "noted: the player's eliminations prove it")
    }

    @Test func aPlayersHiddenSingleAndFullHouseGoInOnTheFirstTap() {
        // A player's Medium game (their digits taken as givens): column 6's only place for a 7 is
        // r2c6 (r3c6 and r4c6 see the 7s at r3c8 and r4c3); with a 9 in r4c6, r3c6 is then the
        // column's last cell.
        let grid = Grid("072345061641800053305610074037150486004068310168403520003001648006534092409086035")!
        guard case .unique(let solution) = BruteForce.analyze(grid) else { Issue.record("not unique"); return }
        let game = Game(GeneratedPuzzle(puzzle: grid, solution: solution, rating: Rater.rate(grid, solution: solution)))
        let (r2c6, r3c6) = (Self.cell(2, 6), Self.cell(3, 6))
        game.toggleNote(2, at: r2c6, kind: .auto); game.toggleNote(9, at: r2c6, kind: .auto)
        game.tapDigit(7, small: true, kind: .auto)
        game.tapCell(r2c6)
        #expect(game.values[r2c6] == 7)
        game.place(9, at: Self.cell(4, 6))
        game.tapDigit(2, small: true, kind: .auto)
        game.tapCell(r3c6)
        #expect(game.values[r3c6] == 2)
    }

    @Test(arguments: [true, false]) func aNakedPairProvesADigitWhenAllowed(_ pairs: Bool) {
        // A player's Medium game (their digits taken as givens): box 8's r7c4 and r9c4 can only be
        // 1 or 4, which leaves r8c6 only the 7, once the player has noted the pair. Smart Entry's
        // page can turn naked pairs off.
        UserDefaults.standard.setVolatileDomain(["smartEntry": true, "smartEntryUses.nakedPairs": pairs, "smartEntryUses.hiddenPairs": false],
                                                forName: UserDefaults.argumentDomain)
        let grid = Grid("039216000008943002642875319016080000090600020003700601300060000900530206060008000")!
        guard case .unique(let solution) = BruteForce.analyze(grid) else { Issue.record("not unique"); return }
        let game = Game(GeneratedPuzzle(puzzle: grid, solution: solution, rating: Rater.rate(grid, solution: solution)))
        let r8c6 = Self.cell(8, 6)
        game.tapDigit(7, small: true, kind: .auto)
        game.tapCell(r8c6)
        #expect(game.values[r8c6] == 0 && game.notes[r8c6] == Mask.bit(7), "the pair isn't noted yet: only the note")
        for c in [Self.cell(7, 4), Self.cell(9, 4)] { for d in [1, 4] { game.toggleNote(d, at: c, kind: .auto) } }
        game.tapCell(r8c6)
        #expect(game.values[r8c6] == (pairs ? 7 : 0))
    }

    @Test(arguments: [true, false]) func aHiddenPairProvesADigitWhenAllowed(_ pairs: Bool) {
        // A player's Hard game: box 8's 3 and 4 can only go in r9c4 and r9c5 (noted there), so
        // r8c6 is the box's only place for the 5.
        UserDefaults.standard.setVolatileDomain(["smartEntry": true, "smartEntryUses.hiddenPairs": pairs],
                                                forName: UserDefaults.argumentDomain)
        let grid = Grid("048000000300204090002050000009000300000003010200069070500610020126890000097002001")!
        guard case .unique(let solution) = BruteForce.analyze(grid) else { Issue.record("not unique"); return }
        let game = Game(GeneratedPuzzle(puzzle: grid, solution: solution, rating: Rater.rate(grid, solution: solution)))
        let r8c6 = Self.cell(8, 6)
        for c in [Self.cell(9, 4), Self.cell(9, 5)] { for d in [3, 4] { game.toggleNote(d, at: c, kind: .auto) } }
        game.tapDigit(5, small: true, kind: .auto)
        game.tapCell(r8c6)
        #expect(game.values[r8c6] == (pairs ? 5 : 0))
    }

    // MARK: Tap and hold

    @Test func holdingACellEntersADigitSmartEntryCantProve() {
        // r1c3 is 4, but nothing proves it yet: a tap only notes it, a hold enters it.
        let c = Self.cell(1, 3)
        arm(4)
        game.holdDigit(4, at: c)
        #expect(game.values[c] == 4)
        game.holdDigit(4, at: c)
        #expect(game.values[c] == 4, "holding the cell's own digit leaves it")
    }

    @Test func holdingAWrongDigitCountsAMistake() {
        let c = Self.cell(1, 3)
        let d = Int(game.values[Geometry.peers[c].first { game.values[$0] != 0 }!])
        game.holdDigit(d, at: c)
        #expect(game.values[c] == UInt8(d) && game.mistakes == 1)
    }

    @Test func holdingAKeyEntersItInTheSelectedCell() {
        let c = Self.cell(1, 3)
        #expect(!game.holdKey(4), "with no cell selected, a hold is just a tap")
        game.selected = c
        #expect(game.holdKey(4))
        #expect(game.values[c] == 4 && game.selected == nil)
    }

    @Test func holdingNeverTouchesAGiven() {
        game.holdDigit(9, at: 0)
        #expect(game.values[0] == 5)
    }

    // MARK: The smart pad (big digits that enter notes)

    @Test func theSmartPadHasNoModeSwitch() {
        #expect(game.usesSmartPad)
        game.switchEntryMode(onePad: true)
        #expect(game.padMode == .digits, "a long press doesn't switch modes")
    }

    /// Its pad has no Notes or Center key to redraw a cell with, so the Note style setting has to
    /// reach the notes already on the board, Fill's included, and the digit already armed.
    @Test func smartEntryNotesFollowTheNoteStyle() {
        func setStyle(_ n: NoteNotation) {
            var settings = UserDefaults.standard.volatileDomain(forName: UserDefaults.argumentDomain)
            settings["noteNotation"] = n.rawValue
            UserDefaults.standard.setVolatileDomain(settings, forName: UserDefaults.argumentDomain)
        }
        let pair = [Self.cell(1, 4), Self.cell(1, 6)], next = Self.cell(9, 1), filled = Self.cell(5, 5)
        func centered(_ cells: [Int]) -> [Bool] { cells.map { game.drawsCentered($0) } }
        setStyle(.auto)
        for d in [2, 6] { game.tapDigit(d, from: .mainPad); pair.forEach { game.tapCell($0) } }
        #expect(centered(pair) == [true, true], "Auto puts a pair in the middle")

        setStyle(.manual)
        #expect(centered(pair) == [false, false], "Manual moves the notes already there to the grid")
        #expect(game.armed?.mode == EntryInterpreter.mode(for: .mainPad, in: game.entryContext), "the 6's key still shows it armed")
        game.tapCell(next)
        #expect(game.notes[next] == Mask.bit(6) && centered([next]) == [false], "the armed 6 notes in the grid")
        setStyle(.auto)
        #expect(centered(pair + [next]) == [true, true, true], "and Auto brings them all back")

        setStyle(.manual)
        game.fillNotes()
        #expect(game.notes[filled] == Mask.bit(5) && centered([filled]) == [false])
        setStyle(.auto)
        #expect(centered([filled]) == [true])
    }

    @Test func theSmartPadTakesOutTheDigitItEntered() {
        let c = Self.cell(5, 3)   // box 4's only 6 after Fill
        game.fillNotes()
        game.selected = c
        game.tapDigit(6, small: true, kind: .auto)
        #expect(game.values[c] == 6)
        game.tapDigit(6, small: true, kind: .auto)
        #expect(game.values[c] == 0 && game.notes[c] & Mask.bit(6) != 0, "the same key undoes it: its notes come back")
        #expect(game.canRedo)
        game.tapDigit(6, small: true, kind: .auto)
        #expect(game.values[c] == 0 && game.notes[c] & Mask.bit(6) == 0, "then the key only toggles the note")
        game.tapDigit(6, small: true, kind: .auto)
        #expect(game.values[c] == 0 && game.notes[c] & Mask.bit(6) != 0)
        game.tapDigit(6, small: true, kind: .auto)
        #expect(game.values[c] == 6, "and the press after a fresh note enters it again")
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
