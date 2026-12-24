#if os(iOS)
import GoogleMobileAds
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
        banner.delegate = context.coordinator
        banner.paidEventHandler = { [weak banner] value in
            if let banner { AdIncome.earned(banner, value) }
        }
        banner.load(Request())
        return banner
    }

    func updateUIView(_ banner: BannerView, context: Context) {}

    final class Coordinator: NSObject, BannerViewDelegate {
        let onLoad: () -> Void
        init(onLoad: @escaping () -> Void) { self.onLoad = onLoad }

        func bannerViewDidReceiveAd(_ bannerView: BannerView) {
            AdIncome.loaded(bannerView)
            onLoad()
        }

        func bannerView(_ bannerView: BannerView, didFailToReceiveAdWithError error: any Error) {
            AdIncome.failed(bannerView, error)
        }

        func bannerViewDidRecordImpression(_ bannerView: BannerView) { AdIncome.displayed(bannerView) }
        func bannerViewDidRecordClick(_ bannerView: BannerView) { AdIncome.opened(bannerView) }
    }
}
#endif
