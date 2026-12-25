import Testing
@testable import Snowdoku

struct AdsToggleTests {
    /// A leftover "off" never hides the ads once Plus or the gift has ended.
    @Test func onlyTheUnlockedSwitchTurnsAdsOff() {
        #expect(Ads.areOn(unlocked: false, wanted: false))
        #expect(Ads.areOn(unlocked: false, wanted: true))
        #expect(!Ads.areOn(unlocked: true, wanted: false))
        #expect(Ads.areOn(unlocked: true, wanted: true))
    }
}
