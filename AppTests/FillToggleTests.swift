import Foundation
import Testing
import SudokuCore
@testable import Snowdoku

/// Fill as a toggle: a second press takes back the notes Fill added that the player hasn't
/// touched since, and nothing the player entered.
@MainActor @Suite(.serialized) struct FillToggleTests {
    static let puzzle = SmartEntryGameTests.puzzle

    let game: Game

    init() {
        UserDefaults.standard.setVolatileDomain(["smartEntry": false, "autoRemoveNotes": true, "delayMistakes": false],
                                                forName: UserDefaults.argumentDomain)
        let grid = Grid(Self.puzzle)!
        guard case .unique(let solution) = BruteForce.analyze(grid) else { fatalError("not unique") }
        game = Game(GeneratedPuzzle(puzzle: grid, solution: solution, rating: Rater.rate(grid, solution: solution)))
    }

    static func cell(_ r: Int, _ c: Int) -> Int { (r - 1) * 9 + c - 1 }

    @Test func aSecondFillClearsTheBoard() {
        game.fillNotes()
        #expect(game.canUnfill)
        game.fillNotes()
        #expect(game.notes.allSatisfy { $0 == 0 })
        #expect(!game.canUnfill)
        game.fillNotes()
        #expect(game.notes[Self.cell(2, 3)] == Mask.bit(2) | Mask.bit(4) | Mask.bit(7), "a third press fills again")
    }

    @Test func notesThePlayerHadBeforeFillStay() {
        let c = Self.cell(2, 3)   // 2 4 7 after Fill
        game.toggleNote(4, at: c)
        game.fillNotes()
        game.fillNotes()
        #expect(game.notes[c] == Mask.bit(4))
    }

    @Test func notesThePlayerTouchedAfterFillStay() {
        let a = Self.cell(2, 3)   // 2 4 7 after Fill
        game.fillNotes()
        game.toggleNote(4, at: a)   // removed: stays removed
        game.toggleNote(4, at: a)   // added back: the player's now
        game.toggleNote(7, at: a)   // removed
        game.fillNotes()
        #expect(game.notes[a] == Mask.bit(4))
    }

    @Test func digitsThePlayerPlacedStay() {
        let c = Self.cell(5, 5)   // only 5 fits
        game.fillNotes()
        game.place(5, at: c)
        game.fillNotes()
        #expect(game.values[c] == 5)
        #expect(game.notes.allSatisfy { $0 == 0 })
    }

    @Test func unfillIsOneUndoStepAndUndoRestoresTheToggle() {
        game.fillNotes()
        let filled = game.notes
        game.fillNotes()
        game.undo()
        #expect(game.notes == filled)
        #expect(game.canUnfill, "undo brings back what Fill can take out")
        game.undo()
        #expect(game.notes.allSatisfy { $0 == 0 } && !game.canUnfill)
        game.redo()
        #expect(game.canUnfill)
    }

    @Test func theToggleSurvivesASaveAndResume() throws {
        let c = Self.cell(2, 3)
        game.toggleNote(4, at: c)
        game.fillNotes()
        let data = try JSONEncoder().encode(game.record)
        let resumed = Game(record: try JSONDecoder().decode(GameRecord.self, from: data))
        #expect(resumed.canUnfill)
        resumed.fillNotes()
        #expect(resumed.notes[c] == Mask.bit(4))
    }

    // MARK: Long-press options

    @Test func fillAllFillsEvenWhenUnfillIsOffered() {
        let c = Self.cell(2, 3)
        game.fillNotes()
        game.toggleNote(4, at: c)
        game.fillAllNotes()
        #expect(game.notes[c] == Mask.bit(2) | Mask.bit(4) | Mask.bit(7))
        game.fillNotes()
        #expect(game.notes.allSatisfy { $0 == 0 }, "notes Fill All put back are Fill's again")
    }

    @Test func clearAllRemovesThePlayersNotesToo() {
        let c = Self.cell(2, 3)
        game.toggleNote(4, at: c)
        game.fillNotes()
        game.clearAllNotes()
        #expect(game.notes.allSatisfy { $0 == 0 })
        #expect(!game.canUnfill)
        game.undo()
        #expect(game.canUnfill && game.notes[c] == Mask.bit(2) | Mask.bit(4) | Mask.bit(7))
    }

    @Test func clearAllWithNoNotesIsNoMove() {
        game.clearAllNotes()
        #expect(!game.canUndo)
    }
}
