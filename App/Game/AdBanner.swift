#if os(iOS)
import GoogleMobileAds
import RevenueCatAdMob
import SwiftUI

/// The game screen's banner (`Ads`): under everything when the controls are under the board, under the
/// keys when they're beside it. It takes no room until an ad arrives, so a blocked or failed ad leaves the
/// board its full size; when one does arrive, the banner opens to the adaptive banner's height.
struct AdBanner: View {
    @State private var ads = Ads.shared
    @State private var width: CGFloat = 0
    @State private var loaded = false

    var body: some View {
        let size = currentOrientationAnchoredAdaptiveBanner(width: max(width, 320))
        ZStack {
            if ads.canShow && width > 0 {
                BannerContainer(size: size) { loaded = true }
                    .frame(width: size.size.width, height: size.size.height)
                    // A new width needs a new banner of that size.
                    .id(size.size.width)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: loaded ? size.size.height : 0)
        .clipped()
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .task { await ads.prepare() }
        .accessibilityIdentifier("adBanner")
    }
}

private struct BannerContainer: UIViewRepresentable {
    let size: AdSize
    let onLoad: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onLoad: onLoad) }

    func makeUIView(context: Context) -> BannerView {
        let banner = BannerView(adSize: size)
        banner.adUnitID = Ads.bannerUnitID
        // RevenueCat's load call: the same request, but it also reports the ad and what it earned, so the charts can
        // add ad income to subscriptions. It wraps the delegate and the paid handler, so never set either on the
        // banner; pass them in here. Keep the placement's name stable.
        banner.loadAndTrack(request: Request(), placement: "game_banner", delegate: context.coordinator)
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
