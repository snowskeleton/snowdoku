#if os(iOS)
import GoogleMobileAds
import RevenueCatAdMob
import SwiftUI

/// A banner (`Ads`). On the game screen it's under everything when the controls are under the board, under the
/// keys when they're beside it. It takes no room until an ad arrives, so a blocked or failed ad leaves the
/// board its full size; when one does arrive, the banner opens to the adaptive banner's height.
struct AdBanner: View {
    /// The name it's reported under, to RevenueCat and in `ad_shown`. Keep these stable.
    var placement = "game_banner"
    var unitID = Ads.bannerUnitID
    /// Whether it may bring up the consent and tracking prompts (`Ads.askedKey`).
    var asksFirst = true
    @State private var ads = Ads.shared
    @State private var width: CGFloat = 0
    @State private var loaded = false

    var body: some View {
        #if DEBUG
        if Ads.usesPlaceholders {
            Color.gray.frame(height: 60).overlay { Text(placement) }
        } else { banner }
        #else
        banner
        #endif
    }

    private var banner: some View {
        let size = currentOrientationAnchoredAdaptiveBanner(width: max(width, 320))
        return ZStack {
            if ads.canShow && width > 0 {
                BannerContainer(size: size, placement: placement, unitID: unitID) {
                    // It also refreshes on its own; count the banner once.
                    if !loaded { Metrics.track("ad_shown", ["placement": placement]) }
                    loaded = true
                }
                    .frame(width: size.size.width, height: size.size.height)
                    // A new width needs a new banner of that size.
                    .id(size.size.width)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: loaded ? size.size.height : 0)
        .clipped()
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .task { if asksFirst || UserDefaults.standard.bool(forKey: Ads.askedKey) { await ads.prepare() } }
        .accessibilityIdentifier("adBanner")
    }
}

private struct BannerContainer: UIViewRepresentable {
    let size: AdSize
    let placement: String
    let unitID: String
    let onLoad: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onLoad: onLoad) }

    func makeUIView(context: Context) -> BannerView {
        let banner = BannerView(adSize: size)
        banner.adUnitID = unitID
        // RevenueCat's load call: the same request, but it also reports the ad and what it earned, so the charts can
        // add ad income to subscriptions. It wraps the delegate and the paid handler, so never set either on the
        // banner; pass them in here.
        banner.loadAndTrack(request: Request(), placement: placement, delegate: context.coordinator)
        return banner
    }

    func updateUIView(_ banner: BannerView, context: Context) {}

    final class Coordinator: NSObject, BannerViewDelegate {
        let onLoad: () -> Void
        init(onLoad: @escaping () -> Void) { self.onLoad = onLoad }
        func bannerViewDidReceiveAd(_ bannerView: BannerView) { onLoad() }
    }
}
#endif
