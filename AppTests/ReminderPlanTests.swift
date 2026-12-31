import Foundation
import Testing
@testable import Snowdoku

struct ReminderPlanTests {
    private let newYork: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/New_York")!
        return c
    }()

    private func at(_ day: Int, _ hour: Int) -> Date {
        newYork.date(from: DateComponents(year: 2027, month: 1, day: day, hour: hour))!
    }

    private func plan(_ now: Date, solved: Set<String> = [], previous: [Reminder] = [], measured: Bool = true,
                      draw: () -> Bool = { false }) -> [Reminder] {
        ReminderPlan.make(now: now, time: 18 * 60, solved: solved, previous: previous, measured: measured, calendar: newYork, draw: draw)
    }

    @Test func threeThenSilence() {
        let p = plan(at(4, 9))
        #expect(p.map(\.fireAt) == [at(5, 18), at(7, 18), at(11, 18)])
        #expect(p.map(\.step) == [1, 2, 3])
        #expect(p.map(\.day) == ["2027-01-05", "2027-01-07", "2027-01-11"])
        #expect(p.allSatisfy { $0.kind == .daily })
    }

    /// 8 PM in New York is already the next UTC day, so its solver has nothing to do at 6 PM tomorrow.
    @Test func skipsADailyAlreadySolved() {
        let p = plan(at(4, 20), solved: ["2027-01-05"])
        #expect(p.map(\.fireAt) == [at(6, 18), at(7, 18), at(11, 18)])
    }

    @Test func onlyALiveStreakIsMentioned() {
        let p = plan(at(4, 9), solved: ["2027-01-03", "2027-01-04"])
        #expect(p.map(\.kind) == [.streak, .daily, .daily])
        #expect(p[0].streak == 2)
        // One day isn't a streak.
        #expect(plan(at(4, 9), solved: ["2027-01-04"])[0].kind == .daily)
    }

    @Test func aDrawStandsUntilTheSlotChanges() {
        let first = plan(at(4, 9), draw: { true })
        #expect(first.allSatisfy { $0.held })
        // Later that day: the same slots, never drawn again.
        #expect(plan(at(4, 21), previous: first, draw: { Issue.record("Drawn again"); return false }) == first)
        // Two days on, day 7 has become the first of a new run: a new draw.
        let later = plan(at(6, 9), previous: first)
        #expect(later.first.map { ($0.day, $0.step, $0.held) } ?? ("", 0, true) == ("2027-01-07", 1, false))
    }

    @Test func nothingIsHeldBackUnmeasured() {
        let held = plan(at(4, 9), draw: { true })
        let p = plan(at(4, 10), previous: held, measured: false, draw: { true })
        #expect(p.allSatisfy { !$0.held && !$0.counted })
        // Measured again: those were never drawn, so they are now.
        #expect(plan(at(4, 11), previous: p, draw: { true }).allSatisfy { $0.held && $0.counted })
    }
}
