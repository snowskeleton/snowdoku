import Foundation
import Testing
import SudokuCore
@testable import Snowdoku

/// Guided mode (`Game.setGuided`): the guide arms each move's digit and the player makes the
/// entry with the board's own taps, holds and drags. A player who follows it solves the puzzle
/// with no mistakes, in every pad layout, and the game is marked as guided for good.
@MainActor @Suite(.serialized) struct GuidedGameTests {
    /// Medium 3: singles, pairs, then a few techniques and the notes they need.
    static let medium = ".7..1.4.62.....71......4.9.8..6...4.......3.9..2......1.8..9.7552.4..8....3......"
    /// Easy 1, all singles and pairs.
    static let easy = "....9..........392..1....7.4..8.91..8.5.......93.61..5.....8...25.3....6.4....5.."

    static func game(_ puzzle: String, settings: [String: any Sendable] = [:]) -> Game {
        var defaults: [String: Any] = ["smartEntry": false, "autoRemoveNotes": true, "delayMistakes": false, "padLayout": "twoPads",
                                       "dragNotes": true]
        for (k, v) in settings { defaults[k] = v }
        UserDefaults.standard.setVolatileDomain(defaults, forName: UserDefaults.argumentDomain)
        let grid = Grid(puzzle)!
        guard case .unique(let solution) = BruteForce.analyze(grid) else { fatalError("not unique") }
        return Game(GeneratedPuzzle(puzzle: grid, solution: solution, rating: Rater.rate(grid, solution: solution)))
    }

    /// Makes the guide's next gesture as the board view would: a tap, a hold, or a drag that
    /// crosses every cell on its line.
    static func step(_ game: Game) {
        guard let m = game.guidedMove, let g = game.guidedGestures.first else { return }
        if g.count == 1 {
            if game.guidedHold { game.holdDigit(m.digit, at: g[0]) } else { game.tapCell(g[0]) }
            return
        }
        game.beginStroke(at: g[0], onePad: Prefs.padLayout == .onePad)
        for (a, b) in zip(g, g.dropFirst()) {
            for c in GuidedSolve.crossed(a, b).sorted(by: { GuidedSolve.distance(a, $0) < GuidedSolve.distance(a, $1) }) {
                game.extendStroke(to: c)
            }
        }
        game.endStroke()
    }

    static func follow(_ game: Game) -> Int {
        var n = 0
        while game.guidedMove != nil && n < 500 {
            step(game)
            n += 1
        }
        return n
    }

    @Test(arguments: [
        ["padLayout": "twoPads", "smartEntry": false],
        ["padLayout": "onePad", "smartEntry": false],
        ["padLayout": "onePad", "smartEntry": true],
        ["padLayout": "twoPads", "smartEntry": true, "dragNotes": false],
    ] as [[String: any Sendable]])
    func followingTheGuideSolves(_ settings: [String: any Sendable]) {
        let game = Self.game(Self.medium, settings: settings)
        game.setGuided(true)
        #expect(game.guided && game.wasGuided)
        let n = Self.follow(game)
        #expect(game.isComplete, "stopped after \(n) moves: \(game.guidedMove.map { "\($0.kind) \($0.digit) \($0.cells) \($0.text)" } ?? "none")")
        #expect(game.mistakes == 0)
        #expect(game.guidedMove == nil)
    }

    @Test func armsTheMovesDigit() {
        let game = Self.game(Self.easy)
        game.setGuided(true)
        let m = game.guidedMove!
        #expect(game.armed?.digit == m.digit)
        #expect(game.armed?.mode == (m.kind == .place ? .value : .note(Prefs.noteNotation.kind)))
        #expect(game.selected == nil)
        // The most placed digit goes first.
        let counts = (1...9).map { d in game.values.filter { $0 == d }.count }
        #expect(counts[m.digit - 1] == counts.max())
    }

    /// Undo takes the guide back with the board: it shows the move it showed at that step, and
    /// redo brings each later move back.
    @Test func undoTakesTheGuideBack() {
        let game = Self.game(Self.medium)
        game.setGuided(true)
        var shown: [Int: GuideMove] = [:]
        for _ in 0..<60 where game.guidedMove != nil {
            shown[game.journal.cursor] = game.guidedMove
            Self.step(game)
        }
        let end = game.journal.cursor
        shown[end] = game.guidedMove
        #expect(end > 20)
        while game.journal.canUndo {
            game.undo()
            #expect(game.guidedMove == shown[game.journal.cursor], "after undo to \(game.journal.cursor)")
        }
        while game.journal.canRedo {
            game.redo()
            #expect(game.guidedMove == shown[game.journal.cursor], "after redo to \(game.journal.cursor)")
        }
        #expect(game.journal.cursor == end)
        // A move made after an undo: the guide carries on from there and still solves it.
        game.undo(); game.undo()
        Self.step(game)
        _ = Self.follow(game)
        #expect(game.isComplete && game.mistakes == 0)
    }

    /// Tapping a pair's cells one at a time: the guide stays on the same move (its drawing doesn't
    /// restart) and only the cells done drop out of its gestures.
    @Test func aMovePartDoneStaysPut() {
        let game = Self.game(Self.easy, settings: ["dragNotes": false])
        game.setGuided(true)
        while let m = game.guidedMove, !(m.kind == .addNotes && m.cells.count >= 2) { Self.step(game) }
        let m = game.guidedMove!
        let count = game.guidedMoveCount
        game.tapCell(m.cells[0])
        #expect(game.guidedMoveCount == count)
        #expect(game.guidedMove?.cells == Array(m.cells.dropFirst()))
        #expect(game.guidedGestures == m.cells.dropFirst().map { [$0] })
        #expect(game.guidedMove?.rays == m.rays)
    }

    /// A single's reasons reach the board as rays, crossing off every other cell in its house.
    @Test func singlesDrawTheirRays() {
        let game = Self.game(Self.easy)
        game.setGuided(true)
        let m = game.guidedMove!
        #expect(m.title == "Single")
        let ctx = BoardContext(game: game, mistakeMode: .conflicts, highlightSame: true, highlightPeers: true)
        #expect(ctx.rays == m.rays && !ctx.rays.isEmpty)
        let others = Set(Geometry.houses[m.houses[0]].filter { game.value($0) == 0 && $0 != m.cells[0] })
        #expect(Set(ctx.rays.flatMap(\.crossed)) == others)
    }

    @Test func noHintsWhileGuided() {
        let game = Self.game(Self.easy)
        game.setGuided(true)
        game.requestHint()
        #expect(game.hint == nil)
        #expect(game.hintsUsed == 0)
    }

    @Test func turningItOffKeepsTheMark() {
        let game = Self.game(Self.easy)
        game.setGuided(true)
        Self.step(game)
        game.setGuided(false)
        #expect(!game.guided && game.guidedMove == nil && game.armed == nil)
        #expect(game.wasGuided, "a game guided once stays out of the statistics")
        let saved = Game(record: game.record)
        #expect(saved.wasGuided && !saved.guided)
    }

    @Test func savedOnResumesGuiding() {
        let game = Self.game(Self.easy)
        game.setGuided(true)
        Self.step(game)
        let saved = Game(record: game.record)
        #expect(saved.guided && saved.guidedMove != nil)
    }

    /// An off-script move that's right is kept, and the guide carries on from the new board.
    @Test func offScriptMoveIsKept() {
        let game = Self.game(Self.easy)
        game.setGuided(true)
        let m = game.guidedMove!
        let other = (0..<81).first { game.values[$0] == 0 && game.solution[$0] != m.digit }!
        game.clearSelection()
        game.place(game.solution[other], at: other)
        #expect(game.values[other] == UInt8(game.solution[other]))
        #expect(game.guidedMove != nil)
        #expect(Self.follow(game) > 0 && game.isComplete && game.mistakes == 0)
    }

    /// A wrong digit: the guide points at it, and tapping it with its digit armed takes it out.
    @Test func wrongDigitIsTakenOut() {
        let game = Self.game(Self.easy)
        game.setGuided(true)
        let c = (0..<81).first { game.values[$0] == 0 }!
        let wrong = game.solution[c] % 9 + 1
        game.clearSelection()
        game.place(wrong, at: c)
        #expect(game.guidedMove?.kind == .clear && game.guidedMove?.cells == [c])
        Self.step(game)
        #expect(game.values[c] == 0)
    }

    /// Every move made with the guide on reads as shown its answer, for the solve report.
    @Test func guidedMovesAreMarkedAnswered() async {
        let game = Self.game(Self.easy)
        game.setGuided(true)
        _ = Self.follow(game)
        let moves = await game.finishedMoves()
        #expect(!moves.isEmpty)
        #expect(moves.allSatisfy { $0.hintLevel == HintLevel.answer.rawValue && !$0.unaided })
    }

    @Test func instructions() {
        let game = Self.game(Self.easy)
        game.setGuided(true)
        var place = game.guidedMove!
        #expect(GuideInstruction.title(place) == "\(place.digit)s · Single")
        place.items = [Candidate(0, 7)]
        #expect(GuideInstruction.text(place, gestures: [[0]], hold: false) == "Tap r1c1 to place 7.")
        #expect(GuideInstruction.text(place, gestures: [[0]], hold: true) == "Hold r1c1 to place 7.")
        var pair = place
        pair.kind = .addNotes
        pair.items = [Candidate(0, 7), Candidate(1, 7)]
        #expect(GuideInstruction.text(pair, gestures: [[0, 1]], hold: false) == "Drag across r1c1 and r1c2 to note 7.")
        #expect(GuideInstruction.text(pair, gestures: [[0], [1]], hold: false) == "Tap each of the green spots to note 7.")
    }
}
