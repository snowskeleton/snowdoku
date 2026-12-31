import Foundation
import Testing
import SudokuCore
@testable import Snowdoku

/// Givens and Fill's notes arriving (`Deal`): in what order, and what ends it.
@MainActor struct DealTests {
    static let puzzle = Grid("530070000600195000098000060800060003400803001700020006060000280000419005000080079")!
    static let givens = (0..<81).filter { puzzle[$0] != 0 }.map { Candidate($0, Int(puzzle[$0])) }

    static func hop(_ numbers: [Candidate]) -> Double {
        let order = numbers.map(\.cell)
        return zip(order, order.dropFirst()).map { hypot(Double($0 / 9 - $1 / 9), Double($0 % 9 - $1 % 9)) }.reduce(0, +) / Double(order.count - 1)
    }

    @Test func everyGivenArrivesOnceSpreadOut() {
        var rng = SplitMix64(seed: 7)
        var spread = 0.0, shuffled = 0.0
        for _ in 0..<200 {
            let order = Deal.spread(Self.givens, beats: Self.givens.count, using: &rng).map(\.number)
            #expect(order.count == Self.givens.count && Set(order) == Set(Self.givens))
            spread += Self.hop(order)
            shuffled += Self.hop(Self.givens.shuffled(using: &rng))
        }
        #expect(spread > shuffled * 1.15, "each digit lands well away from the last: \(spread / 200) against \(shuffled / 200)")
    }

    @Test func bubblesAreGoneAtTheEnd() {
        let deal = Deal(.givens, Self.givens, interval: 0.04)
        for i in deal.order.indices {
            let b = DealBubble(time: deal.duration - deal.launch(i))
            #expect(b.bubble == 0 && b.pop == nil && abs(b.contents - 1) < 0.01)
        }
    }

    /// However many there are, and at any speed: never more at a time than the limit asks for, and
    /// two from one box only when the box has more than there are beats.
    @Test(arguments: [0.05, 0.15, 0.5], [5, 40, 100, 1000]) func candidatesAreInWithinTheLimit(interval: Double, most: Int) {
        let g = Game(onboarding: Self.puzzle, solution: BruteForce.solution(Self.puzzle)!)
        g.fillAllNotes()
        let all = Array((0..<81).flatMap { c in Mask.digits(g.notes[c]).map { Candidate(c, $0) } }.shuffled().prefix(most))
        for _ in 0..<20 {
            let deal = Deal(.notes, all, interval: interval)
            #expect(deal.order.count == all.count && Set(deal.order) == Set(all))
            #expect(deal.duration <= Deal.notesLimit)
            let limit = Int((Deal.notesLimit - DealBubble.duration) / interval) + 1
            let boxes = Dictionary(grouping: all) { GlassHighlights.box(of: $0.cell) }.mapValues(\.count)
            for beat in Dictionary(grouping: deal.order.indices, by: { deal.beats[$0] }).values {
                #expect(beat.count <= (all.count + limit - 1) / limit)
                let same = Dictionary(grouping: beat) { GlassHighlights.box(of: deal.order[$0].cell) }.values.map(\.count).max()!
                #expect(same <= (boxes.values.max()! + limit - 1) / limit)
            }
        }
    }

    @Test func actionsDontEndIt() {
        let g = Game(onboarding: Self.puzzle, solution: BruteForce.solution(Self.puzzle)!)
        g.deal = Deal(.givens, Self.givens)
        g.hold(.dealing)
        g.tapCell(2)
        #expect(g.deal != nil && g.isPaused)
        g.finishDeal()
        #expect(g.deal == nil && !g.isPaused)
    }

    @Test func fillDealsOnlyTheCandidatesItAdds() {
        let g = Game(onboarding: Self.puzzle, solution: BruteForce.solution(Self.puzzle)!)
        g.toggleNote(1, at: 2)
        g.dealNotes(g.fillNotes)
        let all = Set((0..<81).flatMap { c in Mask.digits(g.notes[c]).map { Candidate(c, $0) } })
        #expect(g.deal?.kind == .notes)
        #expect(Set(g.deal?.order ?? []) == all.subtracting([Candidate(2, 1)]))
        g.finishDeal()
        g.dealNotes(g.fillNotes)
        #expect(g.deal == nil, "taking the notes back out deals nothing")
    }
}
