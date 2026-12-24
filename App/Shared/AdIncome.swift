#if os(iOS)
import GoogleMobileAds
import RevenueCat

/// Tells RevenueCat about the banner's ads and what each one earned, so its charts add ad income to
/// subscriptions, per player and per Apple Ads campaign (`Plus.start` turns on install tracking).
///
/// RevenueCat's own AdMob package does the same, but it brings in all of its paywall UI, which Snowdoku
/// doesn't use; this is its banner part, on the SDK's public `adTracker`. Earnings only arrive with
/// "Impression-level ad revenue" on in AdMob. Test ads and sandbox builds show up as sandbox data.
@MainActor
enum AdIncome {
    /// Where the banner is, as the charts name it. Keep it stable.
    private static let placement = "game_banner"

    static func loaded(_ banner: BannerView) {
        guard Purchases.isConfigured else { return }
        Purchases.shared.adTracker.trackAdLoaded(.init(
            networkName: network(banner), mediatorName: .adMob, adFormat: .banner, placement: placement,
            adUnitId: banner.adUnitID ?? "", impressionId: impression(banner)))
    }

    static func failed(_ banner: BannerView, _ error: Error) {
        guard Purchases.isConfigured else { return }
        Purchases.shared.adTracker.trackAdFailedToLoad(.init(
            mediatorName: .adMob, adFormat: .banner, placement: placement,
            adUnitId: banner.adUnitID ?? "", mediatorErrorCode: (error as NSError).code))
    }

    static func displayed(_ banner: BannerView) {
        guard Purchases.isConfigured else { return }
        Purchases.shared.adTracker.trackAdDisplayed(.init(
            networkName: network(banner), mediatorName: .adMob, adFormat: .banner, placement: placement,
            adUnitId: banner.adUnitID ?? "", impressionId: impression(banner)))
    }

    static func opened(_ banner: BannerView) {
        guard Purchases.isConfigured else { return }
        Purchases.shared.adTracker.trackAdOpened(.init(
            networkName: network(banner), mediatorName: .adMob, adFormat: .banner, placement: placement,
            adUnitId: banner.adUnitID ?? "", impressionId: impression(banner)))
    }

    static func earned(_ banner: BannerView, _ value: AdValue) {
        guard Purchases.isConfigured else { return }
        Purchases.shared.adTracker.trackAdRevenue(.init(
            networkName: network(banner), mediatorName: .adMob, adFormat: .banner, placement: placement,
            adUnitId: banner.adUnitID ?? "", impressionId: impression(banner),
            revenueMicros: micros(value.value), currency: value.currencyCode, precision: precision(value.precision)))
    }

    /// AdMob gives whole currency units ($0.0007); RevenueCat takes millionths of one (700).
    static func micros(_ value: NSDecimalNumber) -> Int {
        Int(value.multiplying(byPowerOf10: 6).int64Value)
    }

    private static func precision(_ precision: AdValuePrecision) -> AdRevenue.Precision {
        switch precision {
        case .precise: .exact
        case .estimated: .estimated
        case .publisherProvided: .publisherDefined
        default: .unknown
        }
    }

    private static func network(_ banner: BannerView) -> String {
        banner.responseInfo?.loadedAdNetworkResponseInfo?.adNetworkClassName ?? ""
    }

    private static func impression(_ banner: BannerView) -> String {
        banner.responseInfo?.responseIdentifier ?? ""
    }
}
#endif
