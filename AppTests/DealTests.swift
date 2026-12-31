import Foundation
import Testing
import SudokuCore
@testable import Snowdoku

/// Givens and Fill's notes arriving (`Deal`): in what order, and what ends it.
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
            let order = Deal.spread(Self.givens, using: &rng).map(\.cell)
            #expect(order.sorted() == Self.givens)
            spread += Self.hop(order)
            shuffled += Self.hop(Self.givens.shuffled(using: &rng))
        }
        #expect(spread > shuffled * 1.15, "each digit lands well away from the last: \(spread / 200) against \(shuffled / 200)")
    }

    @Test func bubblesAreGoneAtTheEnd() {
        let deal = Deal(.givens, cells: Self.givens, interval: 0.04)
        for i in deal.order.indices {
            let b = DealBubble(time: deal.duration - deal.launch(i))
            #expect(b.bubble == 0 && b.pop == nil && abs(b.contents - 1) < 0.01)
        }
    }

    @Test func notesArriveTwoOrThreeAtATimeFromDifferentBoxes() {
        var rng = SplitMix64(seed: 7)
        let empty = (0..<81).filter { Self.puzzle[$0] == 0 }
        for _ in 0..<200 {
            let dealt = Deal.spread(empty, perBeat: 2...3, using: &rng)
            #expect(dealt.map(\.cell).sorted() == empty)
            let beats = Dictionary(grouping: dealt, by: \.beat)
            #expect(beats.keys.sorted() == Array(0..<beats.count))
            for b in beats.values {
                #expect(b.count <= 3 && Set(b.map { GlassHighlights.box(of: $0.cell) }).count == b.count)
            }
            #expect(beats.count < empty.count * 6 / 10, "\(beats.count) beats for \(empty.count) cells")
        }
    }

    @Test func actionsDontEndIt() {
        let g = Game(onboarding: Self.puzzle, solution: BruteForce.solution(Self.puzzle)!)
        g.deal = Deal(.givens, cells: Self.givens)
        g.hold(.dealing)
        g.tapCell(2)
        #expect(g.deal != nil && g.isPaused)
        g.finishDeal()
        #expect(g.deal == nil && !g.isPaused)
    }

    @Test func fillDealsOnlyCellsThatWereEmpty() {
        let g = Game(onboarding: Self.puzzle, solution: BruteForce.solution(Self.puzzle)!)
        g.toggleNote(1, at: 2)
        g.dealNotes(g.fillNotes)
        #expect(g.deal?.kind == .notes)
        #expect(g.deal?.order.sorted() == (0..<81).filter { Self.puzzle[$0] == 0 && $0 != 2 })
        g.finishDeal()
        g.dealNotes(g.fillNotes)
        #expect(g.deal == nil, "taking the notes back out deals nothing")
    }
}
