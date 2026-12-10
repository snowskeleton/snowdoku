import Foundation
import Testing
@testable import SudokuCore

/// Shuffling a game in progress: the journal seen through a `GridTransform` is the same game.
@Suite struct JournalTransformTests {
    static let puzzle = "530070000600195000098000060800060003400803001700020006060000280000419005000080079"

    @Test func symmetriesMoveCellsAsNamed() {
        // r1c1 → flip: r9c1; mirror: r1c9; rotate (clockwise): r1c9; r9c1 → rotate: r1c1.
        #expect(GridTransform.flip.cell(0) == 72)
        #expect(GridTransform.mirror.cell(0) == 8)
        #expect(GridTransform.rotate.cell(0) == 8)
        #expect(GridTransform.rotate.cell(72) == 0)
        let g = Grid(Self.puzzle)!
        for t in [GridTransform.flip, .mirror, .rotate] {
            let moved = t.apply(g)
            for c in 0..<81 { #expect(moved.cells[t.cell(c)] == g.cells[c]) }
        }
    }

    @Test func aTransformedJournalIsTheSameGame() throws {
        var j = Journal(values: Grid(Self.puzzle)!.cells)
        let settings = BoardRules.Settings(smartEntry: false)
        var t = 0.0
        func run(_ cmd: Command) {
            t += 1
            if case let .apply(resolved, changes) = BoardRules.resolve(cmd, in: j, settings: settings) {
                j.append(Action(source: .player, command: resolved, changes: changes), at: t)
            }
        }
        run(.fill(kind: .grid))
        run(.place(digit: 4, cell: 2))
        run(.toggleNote(digit: 2, cell: 3, kind: .grid, confirms: false))
        run(.place(digit: 9, cell: 5))
        j.undo(at: 10)
        j.noteMistake(Candidate(5, 9), at: 11)

        var rng = SystemRandomNumberGenerator()
        for tr in [GridTransform.flip, .mirror, .rotate, .relabel(using: &rng), .random(using: &rng)] {
            let k = j.transformed(by: tr)
            #expect(k.values == tr.cells(j.values.map(tr.digit)))
            #expect(k.notes == tr.cells(j.notes.map(tr.mask)))
            #expect(k.fillOwned == tr.cells(j.fillOwned.map(tr.mask)))
            #expect(k.mistakes == j.mistakes && k.canRedo == j.canRedo && k.count == j.count)
            // Redo brings back the same move, moved.
            var r = k; r.redo(at: 12)
            var o = j; o.redo(at: 12)
            #expect(r.values == tr.cells(o.values.map(tr.digit)))
            // And it saves and loads as itself.
            let loaded = try JSONDecoder().decode(Journal.self, from: JSONEncoder().encode(k))
            #expect(loaded.values == k.values && loaded.notes == k.notes)
        }
    }
}
