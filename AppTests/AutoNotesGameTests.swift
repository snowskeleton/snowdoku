import Foundation
import Testing
import SudokuCore
@testable import Snowdoku

/// The Auto note style centers a cell's notes only when they're locked: a naked single, pair,
/// triple or quad in one of its houses.
@MainActor @Suite(.serialized) struct AutoNotesGameTests {
    static func cell(_ r: Int, _ c: Int) -> Int { (r - 1) * 9 + c - 1 }

    let game: Game

    init() {
        UserDefaults.standard.setVolatileDomain(["smartEntry": false, "smartEntrySkipsClashes": false, "autoRemoveNotes": true, "noteNotation": "auto"],
                                                forName: UserDefaults.argumentDomain)
        let grid = Grid(SmartEntryGameTests.puzzle)!
        guard case .unique(let solution) = BruteForce.analyze(grid) else { fatalError("not unique") }
        game = Game(GeneratedPuzzle(puzzle: grid, solution: solution, rating: Rater.rate(grid, solution: solution)))
    }

    func note(_ digits: [Int], _ r: Int, _ c: Int) {
        for d in digits { game.toggleNote(d, at: Self.cell(r, c), kind: .auto) }
    }

    func centered(_ r: Int, _ c: Int) -> Bool { game.drawsCentered(Self.cell(r, c)) }

    @Test func onlyLockedNotesAreCentered() {
        // Row 1's empty cells are c3, c4, c6, c7, c8 and c9.
        note([4, 6, 8], 1, 6)
        #expect(!centered(1, 6))
        note([1, 2], 1, 3)
        #expect(!centered(1, 3))
        note([1, 2], 1, 4)
        #expect(centered(1, 3) && centered(1, 4))
        // A triple whose cells don't each hold all three digits.
        note([4, 6], 1, 7)
        #expect(!centered(1, 6) && !centered(1, 7))
        note([6, 8], 1, 8)
        #expect(centered(1, 6) && centered(1, 7) && centered(1, 8))
        note([9], 1, 9)
        #expect(centered(1, 9))
    }
}
