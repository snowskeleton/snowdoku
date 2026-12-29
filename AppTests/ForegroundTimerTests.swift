import Foundation
import Testing
@testable import Snowdoku

struct ForegroundTimerTests {
    private let start = Date(timeIntervalSince1970: 1_000)

    @Test func repeatedActivationsAreOneVisit() {
        var t = ForegroundTimer()
        let entered1 = t.enter(at: start)
        #expect(entered1)
        let entered2 = t.enter(at: start + 40)
        #expect(!entered2)
        let seconds3 = t.leave(at: start + 90.9)
        #expect(seconds3 == 90)
        let seconds4 = t.leave(at: start + 95)
        #expect(seconds4 == nil)
        let entered5 = t.enter(at: start + 500)
        #expect(entered5)
        let seconds6 = t.leave(at: start + 510)
        #expect(seconds6 == 10)
    }

    @Test func restartingDropsTheTimeBefore() {
        var t = ForegroundTimer()
        t.restart(at: start)
        #expect(t.since == nil)
        _ = t.enter(at: start)
        t.restart(at: start + 60)
        let seconds7 = t.leave(at: start + 75)
        #expect(seconds7 == 15)
    }
}
