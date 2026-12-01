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
            switch Int.random(in: 0..<10, using: &rng) {
            case 0..<4: run(.toggleNote(digit: d, cell: c, kind: .auto, confirms: true))
            case 4: run(.place(digit: d, cell: c))
            case 5: run(.clear(cells: [c]))
            case 6: run(.fill(kind: .grid))
            case 7: j.undo(at: t)
            case 8: j.redo(at: t)
            default: run(.setNote(digit: d, cells: [c, (c + 1) % 81], adding: true, kind: .grid))
            }
        }
        let r = try reloaded()
        #expect(r.values == j.values && r.notes == j.notes && r.styles == j.styles)
        #expect(r.everNoted == j.everNoted && r.fillOwned == j.fillOwned && r.refillable == j.refillable)
        #expect(r.cursor == j.cursor && r.timeline == j.timeline)
        // Undoing everything gets back to the start.
        var u = j
        while u.canUndo { u.undo(at: 0) }
        #expect(u.board == u.start && u.everNoted == u.start.map(\.notes))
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
        run(.setNote(digit: 4, cells: [2, 3], adding: true, kind: .grid))
        #expect(j.justNoted == [Candidate(2, 4), Candidate(3, 4)])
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
}
