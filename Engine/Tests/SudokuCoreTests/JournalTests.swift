import Foundation
import Testing
@testable import SudokuCore

/// The journal and the rules that write it: the board always equals the start plus the
/// timeline, history facts come from it, and it saves and loads to the same thing.
@Suite struct JournalTests {
    static let puzzle = "530070000600195000098000060800060003400803001700020006060000280000419005000080079"
    static func cell(_ r: Int, _ c: Int) -> Int { (r - 1) * 9 + c - 1 }

    var j = Journal(values: Grid(puzzle)!.cells)
    var settings = BoardRules.Settings(smartEntry: true)
    var t = 0.0

    /// Resolves and applies a command as `Game` does; returns the outcome.
    @discardableResult
    mutating func run(_ cmd: Command, source: Action.Source = .player) -> BoardRules.Outcome {
        t += 1
        let out = BoardRules.resolve(cmd, in: j, settings: settings)
        switch out {
        case let .apply(resolved, changes): j.append(Action(source: source, command: resolved, changes: changes), at: t)
        case .undo: j.undo(at: t)
        default: break
        }
        return out
    }

    func reloaded() throws -> Journal {
        try JSONDecoder().decode(Journal.self, from: JSONEncoder().encode(j))
    }

    // MARK: Board and undo

    @Test mutating func aPlacementTakesItsPeersNotesAndUndoesAsOne() {
        let a = Self.cell(1, 3), peer = Self.cell(2, 3)
        run(.toggleNote(digit: 4, cell: peer, kind: .grid, confirms: false))
        run(.place(digit: 4, cell: a))
        #expect(j.values[a] == 4 && j.notes[peer] == 0)
        let causes = j.latestAction!.changes.map(\.cause)
        #expect(causes == [.direct, .autoRemoved])
        j.undo(at: 9)
        #expect(j.values[a] == 0 && j.notes[peer] == Mask.bit(4))
        j.redo(at: 10)
        #expect(j.values[a] == 4 && j.notes[peer] == 0)
    }

    @Test mutating func aNewActionDropsWhatWasUndone() {
        run(.toggleNote(digit: 4, cell: 2, kind: .grid, confirms: false))
        run(.toggleNote(digit: 5, cell: 2, kind: .grid, confirms: false))
        j.undo(at: 9)
        #expect(j.canRedo)
        run(.toggleNote(digit: 6, cell: 2, kind: .grid, confirms: false))
        #expect(!j.canRedo && j.notes[2] == Mask.bit(4) | Mask.bit(6))
    }

    @Test mutating func rewindCantBeRedone() {
        run(.place(digit: 4, cell: Self.cell(1, 3)))
        run(.place(digit: 1, cell: Self.cell(1, 4)))
        j.rewind(2, at: 9)
        #expect(j.values[Self.cell(1, 3)] == 0 && !j.canRedo && !j.canUndo)
    }

    @Test mutating func randomPlayMatchesARefoldAndSurvivesAReload() throws {
        var rng = SystemRandomNumberGenerator()
        for _ in 0..<400 {
            let c = Int.random(in: 0..<81, using: &rng), d = Int.random(in: 1...9, using: &rng)
            switch Int.random(in: 0..<11, using: &rng) {
            case 0..<4: run(.toggleNote(digit: d, cell: c, kind: .auto, confirms: true))
            case 4: run(.place(digit: d, cell: c))
            case 5: run(.clear(cells: [c]))
            case 10: run(.toggleNote(digit: d, cell: c, kind: .auto, confirms: true)); run(.toggleNote(digit: d, cell: c, kind: .auto, confirms: true))
            case 6: run(.fill(kind: .grid))
            case 7: j.undo(at: t)
            case 8: j.redo(at: t)
            default: run(.setNote(digit: d, cells: [c, (c + 1) % 81], adding: true, kind: .grid))
            }
        }
        let r = try reloaded()
        #expect(r.values == j.values && r.notes == j.notes && r.styles == j.styles)
        #expect(r.everNoted == j.everNoted && r.fillOwned == j.fillOwned && r.refillable == j.refillable)
        #expect(r.ruledOut == j.ruledOut)
        #expect(r.declined == j.declined)
        #expect(r.cursor == j.cursor && r.timeline == j.timeline)
        // Undoing everything gets back to the start.
        var u = j
        while u.canUndo { u.undo(at: 0) }
        #expect(u.board == u.start && u.everNoted == u.start.map(\.notes))
        #expect(u.ruledOut.allSatisfy { $0 == 0 })
        // Only placements an undo took back stay declined (`Journal.declined`).
        let placed = Set(j.entries.compactMap { e -> Candidate? in
            guard case .action(let a) = e.kind, a.source == .player else { return nil }
            return a.changes.first { $0.cause != .autoRemoved && $0.after.value != 0 }.map { Candidate($0.cell, Int($0.after.value)) }
        })
        #expect((0..<81).allSatisfy { c in Mask.digits(u.declined[c]).allSatisfy { placed.contains(Candidate(c, $0)) } })
    }

    @Test mutating func countsSurviveUndoAndReload() throws {
        j.noteMistake(Candidate(2, 1), at: 1)
        j.noteHint(at: 2)
        run(.place(digit: 4, cell: 2))
        j.undo(at: 3)
        let r = try reloaded()
        #expect(r.mistakes == 1 && r.hintsUsed == 1)
    }

    @Test mutating func aNoteToggleSavesSmall() throws {
        run(.toggleNote(digit: 4, cell: 2, kind: .auto, confirms: true))
        let line = Journal.line(j.entries[0])
        #expect(line.utf8.count < 50, "\(line)")
        #expect(Journal.entry(line).map(Journal.line) == line)
    }

    // MARK: History facts

    @Test mutating func everNotedKeepsRemovedNotesUntilADigit() {
        let c = Self.cell(1, 3)
        run(.toggleNote(digit: 4, cell: c, kind: .grid, confirms: false))
        run(.toggleNote(digit: 4, cell: c, kind: .grid, confirms: false))
        #expect(j.notes[c] == 0 && j.everNoted[c] == Mask.bit(4))
        run(.place(digit: 1, cell: c))
        #expect(j.everNoted[c] == 0)
        j.undo(at: 9)
        #expect(j.everNoted[c] == Mask.bit(4))
    }

    @Test mutating func justNotedAndLatestPlacementOnlyLastOneMove() {
        run(.setNote(digit: 2, cells: [2, 3], adding: true, kind: .grid))
        #expect(j.justNoted == [Candidate(2, 2), Candidate(3, 2)])
        j.undo(at: 9)
        #expect(j.justNoted.isEmpty)
        run(.place(digit: 4, cell: 2))
        #expect(j.latestPlacement == Candidate(2, 4))
        j.noteHint(at: 10)
        #expect(j.latestPlacement == Candidate(2, 4), "a hint shown doesn't change the board")
    }

    @Test mutating func reenteringTheDigitJustPlacedUndoesIt() {
        run(.toggleNote(digit: 4, cell: 2, kind: .grid, confirms: false))
        run(.place(digit: 4, cell: 2))
        #expect(run(.place(digit: 4, cell: 2)) == .undo)
        #expect(j.values[2] == 0 && j.notes[2] == Mask.bit(4))
        settings.reenterUndoes = false
        run(.place(digit: 4, cell: 2))
        run(.place(digit: 4, cell: 2))
        #expect(j.values[2] == 0 && j.notes[2] == 0, "without the setting it just erases")
    }

    @Test mutating func typoProtectionRefuses() {
        run(.place(digit: 4, cell: 2))
        #expect(run(.place(digit: 1, cell: 2)) == .refuse(cell: 2))
        settings.protectValues = false
        run(.place(digit: 1, cell: 2))
        #expect(j.values[2] == 1)
    }

    @Test mutating func smartEntryPromotesAnEarnedNote() {
        let c = Self.cell(2, 3)   // 2 4 7 after Fill
        run(.fill(kind: .auto))
        run(.toggleNote(digit: 4, cell: c, kind: .auto, confirms: true))
        run(.toggleNote(digit: 7, cell: c, kind: .auto, confirms: true))
        run(.toggleNote(digit: 2, cell: c, kind: .auto, confirms: true))
        #expect(j.values[c] == 2)
        #expect(j.latestAction!.changes.first!.cause == .smartEntry)
        #expect(j.latestPlacement == Candidate(c, 2))
    }

    // MARK: Fill

    @Test mutating func fillUnfillAndRefill() {
        let c = Self.cell(2, 3)
        #expect(run(.fill(kind: .auto)) != .nothing)
        #expect(j.latestAction!.command == .fillAll(kind: .auto) && j.styles[c] == .auto)
        run(.toggleNote(digit: 4, cell: c, kind: .auto, confirms: false))
        run(.fill(kind: .auto))
        #expect(j.latestAction!.command == .unfill)
        #expect(j.notes.allSatisfy { $0 == 0 })
        run(.fill(kind: .auto))
        #expect(j.latestAction!.command == .refill(kind: .auto))
        #expect(j.notes[c] == Mask.bit(2) | Mask.bit(7))
    }

    @Test mutating func aPlacedDigitEndsFillsClaim() {
        run(.fill(kind: .grid))
        run(.place(digit: 2, cell: Self.cell(2, 3)))
        #expect(j.fillOwned[Self.cell(2, 3)] == 0)
        #expect(j.fillOwned[Self.cell(2, 2)] & Mask.bit(2) == 0, "the auto-removed note is touched too")
    }

    // MARK: Smart Entry (positions in the puzzle: r1c3 can be 1 2 4 and is 4; r1c4 is 2 or 6)

    mutating func tap(_ d: Int, _ r: Int, _ c: Int) { run(.toggleNote(digit: d, cell: Self.cell(r, c), kind: .grid, confirms: true)) }

    @Test mutating func aProvenDigitGoesInOnTheFirstPress() {
        // r5c3 is box 4's only 6: no note, no double-tap.
        tap(6, 5, 3)
        #expect(j.values[Self.cell(5, 3)] == 6 && j.latestAction!.changes.first!.cause == .smartEntry)
    }

    @Test mutating func removedNotesAreRuledOutAndAddingOneBackUnrulesIt() {
        let c = Self.cell(1, 3)
        for d in [1, 2, 4] { tap(d, 1, 3) }
        tap(1, 1, 3)
        #expect(j.ruledOut[c] == Mask.bit(1))
        tap(1, 1, 3)
        #expect(j.ruledOut[c] == 0 && j.notes[c] & Mask.bit(1) != 0)
    }

    @Test mutating func aStrayNoteTakenBackRulesNothingOut() {
        let c = Self.cell(1, 3)
        tap(1, 1, 3); tap(1, 1, 3)          // a mis-tap, cleared at once
        #expect(j.latestAction!.changes.first!.cause == .takenBack && j.ruledOut[c] == 0)
        tap(2, 1, 3)
        tap(1, 9, 1)                         // any other move
        tap(2, 1, 3)                         // meant to take it out
        #expect(j.values[c] == 0 && j.notes[c] == 0, "1 and 4 were never ruled out")
    }

    @Test mutating func unfillClearAllAndEraseRuleNothingOut() {
        let c = Self.cell(1, 3)
        run(.fill(kind: .grid)); run(.fill(kind: .grid))
        #expect(j.notes.allSatisfy { $0 == 0 } && j.ruledOut.allSatisfy { $0 == 0 }, "Unfill isn't an elimination")
        run(.fillAll(kind: .grid))
        tap(1, 1, 3)
        #expect(j.ruledOut[c] == Mask.bit(1))
        run(.clear(cells: [c]))
        #expect(j.ruledOut[c] == 0, "Erase starts the cell over")
        run(.fillAll(kind: .grid)); tap(1, 1, 3)
        run(.clearAllNotes)
        #expect(j.ruledOut.allSatisfy { $0 == 0 })
        tap(1, 1, 3); tap(1, 9, 1); tap(1, 1, 3)
        #expect(j.values[c] == 0, "a first note after starting over proves nothing")
    }

    @Test mutating func aDragThatOvershootsTwiceEntersNothing() {
        run(.setNote(digit: 2, cells: [Self.cell(1, 3), Self.cell(1, 4), Self.cell(1, 6)], adding: true, kind: .grid))
        tap(2, 1, 6)
        tap(2, 1, 4)
        #expect(j.values[Self.cell(1, 4)] == 0 && j.notes[Self.cell(1, 4)] == 0)
    }

    @Test mutating func oneRuledOutCellDoesntProveAHouse() {
        for d in [1, 2, 4] { tap(d, 1, 3) }
        tap(2, 1, 3)                         // 2 ruled out of r1c3
        tap(2, 1, 4); tap(6, 1, 4)
        tap(2, 1, 4)                         // and out of r1c4: it's elsewhere in row 1
        #expect(j.values[Self.cell(1, 4)] == 0 && j.notes[Self.cell(1, 4)] == Mask.bit(6))
    }

    @Test mutating func otherDigitsNotesDontAccountForThisOne() {
        // A digit at a time: 2s across row 1 (a 4 where 2 can't go), then the first 8.
        for c in [3, 4, 6, 8, 9] { tap(2, 1, c) }
        tap(4, 1, 7); tap(8, 1, 7)
        tap(1, 9, 1)
        tap(8, 1, 7)
        #expect(j.values[Self.cell(1, 7)] == 0 && j.notes[Self.cell(1, 7)] == Mask.bit(4))
    }

    @Test mutating func pressingTheDigitRightAfterUndoesItAndDeclinesIt() throws {
        let c = Self.cell(1, 3), peer = Self.cell(2, 3)
        run(.fillAll(kind: .grid))
        tap(1, 1, 3); tap(4, 1, 3)           // leaves 2, wrongly
        let before = j.board
        tap(2, 1, 3)
        #expect(j.values[c] == 2 && j.notes[peer] & Mask.bit(2) == 0)
        #expect(run(.toggleNote(digit: 2, cell: c, kind: .grid, confirms: true)) == .undo)
        #expect(j.board == before, "every cell as it was, the cell's own note included")
        #expect(j.declined[c] == Mask.bit(2) && j.canRedo)
        #expect(try reloaded().declined == j.declined, "worked out again from the saved undo")
        tap(2, 1, 3)
        #expect(j.values[c] == 0 && j.notes[c] == 0, "declined: the next press only toggles the note")
        tap(2, 1, 3)
        #expect(j.values[c] == 0 && j.notes[c] == Mask.bit(2))
        #expect(j.declined[c] == 0, "noting it again ends the decline")
        tap(2, 1, 3)
        #expect(j.values[c] == 2, "so the press after enters it again")
    }

    @Test mutating func redoPutsADeclinedDigitBackAndUndoDeclinesIt() {
        let c = Self.cell(5, 3)
        tap(6, 5, 3); tap(6, 5, 3)
        #expect(j.values[c] == 0 && j.declined[c] == Mask.bit(6))
        j.redo(at: t)
        #expect(j.values[c] == 6 && j.declined[c] == 0)
        j.undo(at: t)
        #expect(j.values[c] == 0 && j.declined[c] == Mask.bit(6), "the Undo key takes a placement back the same way")
    }

    @Test mutating func aDeclineGoesWithTheHistoryItFollowed() {
        let c = Self.cell(5, 3)
        tap(1, 9, 1)
        tap(6, 5, 3); tap(6, 5, 3)
        #expect(j.declined[c] == Mask.bit(6))
        j.undo(at: t)
        #expect(j.declined[c] == 0, "undone past it")
        j.redo(at: t)
        #expect(j.declined[c] == Mask.bit(6), "and back")
        j.undo(at: t)
        tap(2, 9, 1)                         // a new history from before it
        #expect(j.declined[c] == 0)
        tap(6, 5, 3)
        #expect(j.values[c] == 6, "so the next press enters it")
    }

    /// Whatever the placement changed, the press right after puts back: a held digit (a plain
    /// placement, which takes the cell's notes and its peers') and a Smart one.
    @Test mutating func aPressRightAfterPutsEveryCellBack() {
        run(.fillAll(kind: .center))
        for (cmd, r, col) in [(Command.place(digit: 2, cell: Self.cell(1, 3)), 1, 3),
                              (.toggleNote(digit: 6, cell: Self.cell(5, 3), kind: .grid, confirms: true), 5, 3)] {
            let before = j.board
            run(cmd)
            let d = Int(j.values[Self.cell(r, col)])
            #expect(d != 0)
            tap(d, r, col)
            #expect(j.board == before)
        }
    }

    @Test mutating func pressingTheDigitLaterJustEmptiesTheCell() {
        let c = Self.cell(5, 3)
        tap(6, 5, 3)
        tap(1, 9, 1)
        tap(6, 5, 3)
        #expect(j.values[c] == 0 && j.notes[c] == 0 && j.declined[c] == Mask.bit(6))
        tap(6, 5, 3)
        #expect(j.values[c] == 0 && j.notes[c] == Mask.bit(6), "declined: the next press only notes it")
        tap(6, 5, 3)
        #expect(j.values[c] == 6)
    }

    @Test mutating func aDifferentDigitOnAFilledCellDoesNothing() {
        tap(6, 5, 3)
        #expect(run(.toggleNote(digit: 3, cell: Self.cell(5, 3), kind: .grid, confirms: true)) == .nothing)
        settings.smartEntry = false
        tap(1, 9, 1)
        #expect(run(.toggleNote(digit: 6, cell: Self.cell(5, 3), kind: .grid, confirms: true)) == .nothing, "no decline without Smart Entry")
    }

    // MARK: Notes across several cells skip clashes

    /// r3c1 shares a box with r1c1's 5 and r3c4 one with r2c6's 5; r3c7 has no 5 among its peers.
    static let clashing5s = [cell(3, 1), cell(3, 4), cell(3, 7)]

    @Test mutating func aDragAddingANoteSkipsCellsWhereItClashes() {
        run(.setNote(digit: 5, cells: Self.clashing5s, adding: true, kind: .grid))
        #expect(Self.clashing5s.map { j.notes[$0] } == [0, 0, Mask.bit(5)])
        #expect(BoardRules.clashingNotes(at: Self.cell(3, 7), values: j.values, notes: j.notes) == 0)
    }

    @Test mutating func aDragOnlyOnClashesChangesNothing() {
        #expect(run(.setNote(digit: 5, cells: [Self.cell(3, 1), Self.cell(3, 4)], adding: true, kind: .grid)) == .nothing)
    }

    @Test mutating func clashingNotesGoInWithTheOptionOff() {
        settings.skipClashingNotes = false
        run(.setNote(digit: 5, cells: Self.clashing5s, adding: true, kind: .grid))
        #expect(Self.clashing5s.allSatisfy { j.notes[$0] == Mask.bit(5) })
        #expect(BoardRules.clashingNotes(at: Self.cell(3, 1), values: j.values, notes: j.notes) == Mask.bit(5))
        j.undo(at: t)
        settings.skipClashingNotes = true; settings.smartEntry = false
        run(.setNote(digit: 5, cells: Self.clashing5s, adding: true, kind: .grid))
        #expect(Self.clashing5s.map { j.notes[$0] } == [0, 0, Mask.bit(5)], "Smart Entry off still skips")
        // Removing never skips.
        run(.setNote(digit: 5, cells: Self.clashing5s, adding: false, kind: .grid))
        #expect(Self.clashing5s.allSatisfy { j.notes[$0] == 0 })
    }

    @Test mutating func aSingleCellPressStillNotesAClash() {
        tap(5, 3, 1)
        #expect(j.notes[Self.cell(3, 1)] == Mask.bit(5) && j.values[Self.cell(3, 1)] == 0)
    }
}
