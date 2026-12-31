import Foundation
import Testing
import SudokuCore
@testable import Snowdoku

/// `Game` on its journal: mistakes and hints that undo can't lower, the wrong-digits hint
/// going back for good, hint notes taking the note style, and saving.
@MainActor @Suite(.serialized) struct JournalGameTests {
    static let puzzle = SmartEntryGameTests.puzzle
    static func cell(_ r: Int, _ c: Int) -> Int { (r - 1) * 9 + c - 1 }

    let game: Game

    init() {
        UserDefaults.standard.setVolatileDomain(["smartEntry": false, "smartEntrySkipsClashes": false, "autoRemoveNotes": true, "delayMistakes": false,
                                                 "mistakeMode": "conflicts", "noteNotation": "auto"],
                                                forName: UserDefaults.argumentDomain)
        let grid = Grid(Self.puzzle)!
        guard case .unique(let solution) = BruteForce.analyze(grid) else { fatalError("not unique") }
        game = Game(GeneratedPuzzle(puzzle: grid, solution: solution, rating: Rater.rate(grid, solution: solution)))
    }

    /// A digit that's wrong in `c` but breaks no rule on the starting board.
    func wrongDigit(_ c: Int) -> Int {
        (1...9).first { d in d != game.solution[c] && !Geometry.peers[c].contains { game.values[$0] == UInt8(d) } }!
    }

    @Test func undoNeverLowersMistakes() {
        let c = Self.cell(1, 3)
        game.place(Int(game.values[Geometry.peers[c].first { game.values[$0] != 0 }!]), at: c)
        #expect(game.mistakes == 1)
        game.undo()
        #expect(game.mistakes == 1 && game.values[c] == 0)
    }

    @Test func theWrongDigitsHintGoesBackForGood() {
        let a = Self.cell(1, 3), b = Self.cell(1, 4)
        game.place(game.solution[a], at: a)
        game.place(wrongDigit(b), at: b)
        game.toggleNote(1, at: Self.cell(9, 1))
        game.requestHint()
        guard case .wrongValues = game.hint?.hint else { Issue.record("expected the wrong-digits hint"); return }
        game.applyHint()
        #expect(game.values[a] == UInt8(game.solution[a]) && game.values[b] == 0)
        #expect(!game.canRedo, "redo can't bring the mistake back")
        #expect(game.hintsUsed == 1)
    }

    /// A note whose digit is already placed in its row, column or box: the hint points it out,
    /// house first, then the note and the placed digit, and applying removes it.
    @Test func theHintPointsOutANoteThatBreaksARule() {
        game.fillNotes()
        let c = (0..<81).first { c in game.values[c] == 0 && Geometry.houses[c / 9].contains { game.values[$0] != 0 } }!
        let placed = Geometry.houses[c / 9].first { game.values[$0] != 0 }!
        let d = Int(game.values[placed])
        game.clearSelection()
        game.toggleNote(d, at: c, kind: .grid)
        #expect(game.notes[c] & Mask.bit(d) != 0)
        game.requestHint()
        guard case .move(let clash) = game.hint?.hint else { Issue.record("expected a move"); return }
        #expect(clash.title == "Clash" && clash.kind == .removeNotes && clash.items == [Candidate(c, d)])
        #expect(clash.text.contains(Geometry.cellName(placed)))
        #expect(game.hint?.level == .nudge)
        game.requestHint()
        #expect(game.hint?.level == .region, "no technique to name")
        game.requestHint(); game.requestHint()
        #expect(game.hint?.level == .answer)
        game.applyHint()
        #expect(game.notes[c] & Mask.bit(d) == 0)
        #expect(game.values[c] == 0)
    }

    @Test func notesAHintRestoresTakeTheNoteStyle() {
        game.fillNotes()
        // Remove the answer's note from a cell, and every other note too.
        let c = Self.cell(2, 3)
        game.clearSelection()
        for d in Mask.digits(game.notes[c]) { game.toggleNote(d, at: c, kind: .auto) }
        #expect(game.notes[c] == 0)
        game.requestHint()
        game.applyHint()
        if game.notes[c] != 0 { #expect(game.noteKind(c) == .auto) }
    }

    @Test func aSavedGameResumesWithItsHistory() throws {
        let c = Self.cell(1, 3)
        game.toggleNote(4, at: c, kind: .center)
        game.place(game.solution[c], at: c)
        game.requestHint()
        let data = try JSONEncoder().encode(game.record)
        let resumed = Game(record: try JSONDecoder().decode(GameRecord.self, from: data))
        #expect(resumed.values == game.values && resumed.notes == game.notes && resumed.hintsUsed == 1)
        resumed.undo()
        #expect(resumed.values[c] == 0 && resumed.notes[c] == Mask.bit(4) && resumed.noteKind(c) == .center)
    }

    @Test func savesFromBeforeTheJournalAreDropped() {
        let d = UserDefaults.standard
        d.set(Data("{}".utf8), forKey: "savedGames")
        _ = SavedGames.load()
        #expect(d.object(forKey: "savedGames") == nil)
    }

    @Test func withDragNotesOffADragIsATapOnItsFirstCell() {
        UserDefaults.standard.setVolatileDomain(["smartEntry": false, "smartEntrySkipsClashes": false, "dragNotes": false],
                                                forName: UserDefaults.argumentDomain)
        game.beginStroke(at: Self.cell(1, 3), onePad: false)
        game.extendStroke(to: Self.cell(1, 4))
        game.endStroke()
        #expect(game.selected == Self.cell(1, 3) && game.multiSelection.isEmpty, "no multi-selection")
        game.armed = ArmedDigit(digit: 4, mode: .note(.grid))
        game.selected = nil
        game.beginStroke(at: Self.cell(1, 3), onePad: false)
        game.extendStroke(to: Self.cell(1, 4))
        game.endStroke()
        #expect(game.notes[Self.cell(1, 3)] == Mask.bit(4) && game.notes[Self.cell(1, 4)] == 0, "the armed note goes in the first cell only")
    }

    @Test func aDragIsOneUndoStep() {
        game.armed = ArmedDigit(digit: 4, mode: .note(.grid))
        game.beginStroke(at: Self.cell(1, 3), onePad: false)
        game.extendStroke(to: Self.cell(1, 4))
        game.extendStroke(to: Self.cell(1, 6))
        game.endStroke()
        #expect([Self.cell(1, 3), Self.cell(1, 4), Self.cell(1, 6)].allSatisfy { game.notes[$0] == Mask.bit(4) })
        game.undo()
        #expect(game.notes.allSatisfy { $0 == 0 } && !game.canUndo)
    }
}
