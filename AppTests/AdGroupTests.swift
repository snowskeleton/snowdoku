import Foundation
import Testing
@testable import Snowdoku

@MainActor struct AdGroupTests {
    private func defaults() -> UserDefaults {
        let name = "AdGroupTests.\(UUID().uuidString)"
        let d = UserDefaults(suiteName: name)!
        d.removePersistentDomain(forName: name)
        return d
    }

    private func group(_ d: UserDefaults) -> AdGroup? { d.string(forKey: AdGroup.key).flatMap(AdGroup.init) }

    @Test func existingInstallsAreGrandfathered() {
        let d = defaults()
        d.set(3, forKey: "settingsVersion")
        #expect(!AdGroup.isNewInstall(d))
        AdGroup.assign(isNew: AdGroup.isNewInstall(d), isOpen: true, in: d)
        #expect(group(d) == .grandfathered)
        #expect(AdGroup.day(in: d) == nil)
    }

    @Test func nobodyIsDrawnWhileTheExperimentIsClosed() {
        let d = defaults()
        AdGroup.assign(isNew: true, isOpen: false, in: d)
        #expect(group(d) == .grandfathered)
        // Still so once it opens.
        AdGroup.assign(isNew: false, isOpen: true, in: d)
        #expect(group(d) == .grandfathered)
    }

    @Test func newInstallsAreDrawnOnceAndCountDays() {
        var seen: Set<AdGroup> = []
        for _ in 0..<200 {
            let d = defaults()
            #expect(AdGroup.isNewInstall(d))
            AdGroup.assign(isNew: true, isOpen: true, in: d)
            let first = group(d)!
            seen.insert(first)
            AdGroup.assign(isNew: false, isOpen: true, in: d)
            #expect(group(d) == first)
        }
        #expect(seen == Set(AdGroup.drawn))

        // Calendar days: a minute past midnight is day 1.
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = .gmt
        let d = defaults(), late = Date(timeIntervalSince1970: 86_400 - 60)
        AdGroup.assign(isNew: true, isOpen: true, in: d, now: late)
        #expect(AdGroup.day(in: d, now: late, calendar: utc) == 0)
        #expect(AdGroup.day(in: d, now: late + 120, calendar: utc) == 1)
    }

    /// `active_day` goes out when this changes, so it must change when `day` does: at the player's midnight,
    /// not UTC's.
    @Test func activeDayTurnsOverWithTheInstallsDay() {
        var newYork = Calendar(identifier: .gregorian)
        newYork.timeZone = TimeZone(identifier: "America/New_York")!
        // 6:30 PM on January 1, New York; UTC's midnight is half an hour later, New York's five and a half.
        let d = defaults(), start = Date(timeIntervalSince1970: 1_767_310_200)
        AdGroup.assign(isNew: true, isOpen: true, in: d, now: start)
        for (hours, day, key) in [(0.0, 0, "2026-01-01"), (1, 0, "2026-01-01"), (6, 1, "2026-01-02")] {
            let now = start + hours * 3600
            #expect(AdGroup.day(in: d, now: now, calendar: newYork) == day)
            #expect(AdGroup.dayKey(now: now, calendar: newYork) == key)
        }
    }

    @Test func fullScreenAdsFollowTheGroup() {
        #expect(!AdGroup.grandfathered.allowsFullScreen(sinceLast: nil))
        #expect(!AdGroup.standard.allowsFullScreen(sinceLast: nil))
        #expect(AdGroup.more.allowsFullScreen(sinceLast: nil))
        #expect(AdGroup.more.allowsFullScreen(sinceLast: 3 * 60))
        #expect(!AdGroup.more.allowsFullScreen(sinceLast: 60))
    }
}
