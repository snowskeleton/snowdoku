import SwiftUI

extension View {
    /// A banner ad under a tab's first page, for the `AdGroup` that gets one. Nothing on the Mac.
    func browseBanner(_ placement: String) -> some View {
        #if os(iOS)
        modifier(BrowseBanner(placement: placement))
        #else
        self
        #endif
    }
}

#if os(iOS)
private struct BrowseBanner: ViewModifier {
    let placement: String
    @AppStorage(Ads.showsKey) private var wantsAds = false
    @AppStorage(AdGroup.key) private var group: AdGroup = .grandfathered

    func body(content: Content) -> some View {
        let shows = Ads.isEnabled && Ads.areOn(unlocked: Ads.isUnlocked, wanted: wantsAds) && group.hasBrowseBanners
        content.safeAreaInset(edge: .bottom, spacing: 0) {
            if shows { AdBanner(placement: placement, unitID: Ads.browseBannerUnitID, asksFirst: false) }
        }
    }
}
#endif
