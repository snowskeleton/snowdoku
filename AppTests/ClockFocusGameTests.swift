import Foundation
import Testing
import SudokuCore
@testable import Snowdoku

/// The clock runs only while the game's window is in front (on the Mac, the key or main window
/// of the active app): losing focus stops it, getting it back restarts it only if it was running.
@MainActor @Suite struct ClockFocusGameTests {
    static let puzzle = "12.......3...7......72.893..12.8......39....8.986..1............5...6..4..63.2.8."

    func game() -> Game {
        let grid = Grid(Self.puzzle)!
        guard case .unique(let solution) = BruteForce.analyze(grid) else { fatalError("not unique") }
        return Game(GeneratedPuzzle(puzzle: grid, solution: solution, rating: Rater.rate(grid, solution: solution)))
    }

    @Test func losingFocusStopsTheClockAndRegainingRestartsIt() {
        let g = game()
        #expect(!g.isPaused)
        g.setFocused(false)
        #expect(g.isPaused)
        let stopped = g.elapsed()
        #expect(g.elapsed(at: .now.addingTimeInterval(60)) == stopped)
        g.setFocused(true)
        #expect(!g.isPaused)
    }

    @Test func aPausedClockStaysPausedWhenFocusReturns() {
        let g = game()
        g.pauseClock()                 // left at Home, or a technique sheet open
        g.setFocused(false)
        g.setFocused(true)
        #expect(g.isPaused)
    }

    @Test func resumingOutOfFocusWaitsForFocus() {
        let g = game()
        g.setFocused(false)
        g.pauseClock()
        g.resumeClock()                // scenePhase turns active with the window still behind another
        #expect(g.isPaused)
        g.setFocused(true)
        #expect(!g.isPaused)
    }

    @Test func pausingOutOfFocusCancelsTheRestart() {
        let g = game()
        g.setFocused(false)            // was running
        g.pauseClock()                 // then the player left the game
        g.setFocused(true)
        #expect(g.isPaused)
    }

    @Test func aNewGameInAnUnfocusedWindowStartsPaused() {
        let store = GameStore(stats: StatsStore(), campaign: CampaignProgress())
        store.isWindowFocused = false
        store.game = game()
        #expect(store.game!.isPaused)
        store.isWindowFocused = true
        #expect(!store.game!.isPaused)
    }
}
