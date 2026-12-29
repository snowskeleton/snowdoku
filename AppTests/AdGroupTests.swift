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

    @Test func fullScreenAdsFollowTheGroup() {
        for g in [AdGroup.grandfathered, .standard, .few] { #expect(!g.allowsFullScreen(.finished, sinceLast: nil)) }
        #expect(AdGroup.lots.allowsFullScreen(.finished, sinceLast: nil))
        #expect(!AdGroup.lots.allowsFullScreen(.finished, sinceLast: 9 * 60))
        #expect(!AdGroup.lots.allowsFullScreen(.left, sinceLast: nil))
        #expect(AdGroup.tons.allowsFullScreen(.left, sinceLast: 3 * 60))
        #expect(!AdGroup.tons.allowsFullScreen(.finished, sinceLast: 60))
    }
}
