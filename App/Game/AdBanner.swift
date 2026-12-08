#if os(iOS)
import GoogleMobileAds
import SwiftUI

/// The banner under the game screen (`Ads`). Its space is reserved from the start, at the adaptive banner's
/// height for the available width, so the board never moves when an ad arrives or fails to.
struct AdBanner: View {
    @State private var ads = Ads.shared
    @State private var width: CGFloat = 0

    var body: some View {
        let size = currentOrientationAnchoredAdaptiveBanner(width: max(width, 320))
        ZStack {
            if ads.canShow && width > 0 {
                BannerContainer(size: size)
                    .frame(width: size.size.width, height: size.size.height)
                    // A new width needs a new banner of that size.
                    .id(size.size.width)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: size.size.height)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .task { await ads.prepare() }
        .accessibilityIdentifier("adBanner")
    }
}

private struct BannerContainer: UIViewRepresentable {
    let size: AdSize

    func makeUIView(context: Context) -> BannerView {
        let banner = BannerView(adSize: size)
        banner.adUnitID = Ads.bannerUnitID
        banner.load(Request())
        return banner
    }

    func updateUIView(_ banner: BannerView, context: Context) {}
}
#endif
