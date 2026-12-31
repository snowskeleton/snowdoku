import Foundation
import Testing
import SudokuCore
@testable import Snowdoku

/// A new game's givens arriving (`Deal`): in what order, and what ends it.
@MainActor struct DealTests {
    static let puzzle = Grid("530070000600195000098000060800060003400803001700020006060000280000419005000080079")!
    static let givens = (0..<81).filter { puzzle[$0] != 0 }

    static func hop(_ order: [Int]) -> Double {
        zip(order, order.dropFirst()).map { hypot(Double($0 / 9 - $1 / 9), Double($0 % 9 - $1 % 9)) }.reduce(0, +) / Double(order.count - 1)
    }

    @Test func everyGivenArrivesOnceSpreadOut() {
        var rng = SplitMix64(seed: 7)
        var spread = 0.0, shuffled = 0.0
        for _ in 0..<200 {
            let order = Deal.spread(Self.givens, using: &rng)
            #expect(order.sorted() == Self.givens)
            spread += Self.hop(order)
            shuffled += Self.hop(Self.givens.shuffled(using: &rng))
        }
        #expect(spread > shuffled * 1.15, "each digit lands well away from the last: \(spread / 200) against \(shuffled / 200)")
    }

    @Test func bubblesAreGoneAtTheEnd() {
        let deal = Deal(cells: Self.givens, interval: 0.04)
        for i in deal.order.indices {
            let b = DealBubble(time: deal.duration - deal.launch(i))
            #expect(b.bubble == 0 && b.pop == nil && abs(b.digit - 1) < 0.01)
        }
    }

    @Test func theFirstActionEndsIt() {
        let g = Game(onboarding: Self.puzzle, solution: BruteForce.solution(Self.puzzle)!)
        g.deal = Deal(cells: Self.givens)
        g.hold(.dealing)
        #expect(g.isPaused)
        g.tapCell(2)
        #expect(g.deal == nil && !g.isPaused && g.selected == 2)
    }
}
