import Foundation
import Testing
import SudokuCore
@testable import Snowdoku

/// Selecting, arming and the long-press mode switch, driven through `Game` the way the board and
/// pads call it. (Which cell a tap or press lands on is the UI tests' job: `BoardGestureTests`.)
@MainActor @Suite(.serialized) struct BoardInputGameTests {
    static let puzzle = SmartEntryGameTests.puzzle
    static func cell(_ r: Int, _ c: Int) -> Int { (r - 1) * 9 + c - 1 }
    let game: Game

    init() {
        UserDefaults.standard.setVolatileDomain(["smartEntry": false, "autoRemoveNotes": true, "delayMistakes": false,
                                                 "noteNotation": "manual", "mistakeMode": "conflicts"],
                                                forName: UserDefaults.argumentDomain)
        let grid = Grid(Self.puzzle)!
        guard case .unique(let solution) = BruteForce.analyze(grid) else { fatalError("not unique") }
        game = Game(GeneratedPuzzle(puzzle: grid, solution: solution, rating: Rater.rate(grid, solution: solution)))
    }

    @Test func tappingSelectsAndTappingAgainDeselects() {
        let a = Self.cell(1, 3), b = Self.cell(9, 1)
        game.tapCell(a)
        #expect(game.selected == a)
        game.tapCell(b)
        #expect(game.selected == b)
        game.tapCell(b)
        #expect(game.selected == nil)
    }

    @Test func anArmedDigitGoesWhereverItsTappedButNeverOnAGiven() {
        game.tapDigit(4, small: false)
        #expect(game.armed == ArmedDigit(digit: 4, mode: .value))
        game.tapCell(Self.cell(1, 3))
        game.tapCell(Self.cell(1, 4))
        #expect(game.values[Self.cell(1, 3)] == 4 && game.values[Self.cell(1, 4)] == 4)
        #expect(game.conflicts.contains(Self.cell(1, 3)) && game.conflicts.contains(Self.cell(1, 4)), "two 4s in row 1")
        game.tapCell(Self.cell(9, 9))
        #expect(game.values[Self.cell(9, 9)] == 9, "a given stays")
        game.tapDigit(4, small: false)
        #expect(game.armed == nil, "tapping the armed digit disarms it")
    }

    @Test func aValueUsesUpTheSelectionSoTheNextDigitArms() {
        game.tapCell(Self.cell(1, 3))
        game.tapDigit(4, small: false)
        #expect(game.values[Self.cell(1, 3)] == 4 && game.selected == nil)
        game.tapDigit(6, small: false)
        #expect(game.armed?.digit == 6)
        game.tapCell(Self.cell(1, 4))
        #expect(game.values[Self.cell(1, 4)] == 6)
    }

    @Test func aNoteKeepsTheSelection() {
        game.tapCell(Self.cell(1, 3))
        game.tapDigit(4, small: true)
        game.tapDigit(7, small: true)
        #expect(game.selected == Self.cell(1, 3))
        #expect(game.notes[Self.cell(1, 3)] == Mask.bit(4) | Mask.bit(7))
    }

    @Test func twoPadsLongPressMovesTheArmedDigitToTheOtherPad() {
        game.switchEntryMode(onePad: false)
        #expect(game.armed == nil, "nothing armed: nothing to switch")
        game.tapDigit(4, small: false)
        game.switchEntryMode(onePad: false)
        #expect(game.armed == ArmedDigit(digit: 4, mode: .note(.grid)))
        game.tapCell(Self.cell(1, 3))
        #expect(game.notes[Self.cell(1, 3)] == Mask.bit(4))
        game.switchEntryMode(onePad: false)
        #expect(game.armed == ArmedDigit(digit: 4, mode: .value), "and back")
    }

    @Test func onePadLongPressTradesDigitsForTheLastNoteMode() {
        #expect(game.padMode == .digits)
        game.switchEntryMode(onePad: true)
        #expect(game.padMode == .notes)
        game.switchEntryMode(onePad: true)
        #expect(game.padMode == .digits)
        game.choosePadMode(.centerNotes)
        game.choosePadMode(.digits)
        game.switchEntryMode(onePad: true)
        #expect(game.padMode == .centerNotes, "returns to the last note mode used")
    }

    @Test func reopeningAHintOnAnUnchangedBoardResumesItForFree() throws {
        game.requestHint()
        game.requestHint()
        let reached = try #require(game.hint).level
        #expect(game.hintsUsed == 1)
        for _ in 0..<2 {
            game.hint = nil
            game.requestHint()
            #expect(game.hint?.level == reached, "back at the level the player reached")
        }
        #expect(game.hintsUsed == 1, "rereading it isn't another hint")
    }
}
