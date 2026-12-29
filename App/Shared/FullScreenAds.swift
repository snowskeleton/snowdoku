#if os(iOS)
import GoogleMobileAds
import RevenueCatAdMob
import UIKit

/// Full-screen ads (AdMob interstitials) between puzzles, for the `AdGroup`s that get them. One is kept
/// loaded; if none is ready when the moment comes, the player just goes on.
@MainActor
final class FullScreenAds: NSObject, FullScreenContentDelegate {
    static let shared = FullScreenAds()

    /// `AD_INTERSTITIAL_UNIT_ID` in `project.yml`. Empty until AdMob has the unit, which keeps the experiment closed.
    nonisolated static let unitID = Bundle.main.object(forInfoDictionaryKey: "SnowdokuInterstitialUnitID") as? String ?? ""

    private var ad: InterstitialAd?
    private var loadedAt = Date.distantPast
    private var loading = false
    private var lastShown: Date?
    private var closed: CheckedContinuation<Void, Never>?

    /// Loads the next ad, if this install gets them and none is ready. Google's ads go stale after an hour.
    func load() {
        if ad != nil, Date.now.timeIntervalSince(loadedAt) > 55 * 60 { ad = nil }
        guard Ads.areOnNow, Ads.shared.canShow, !Self.unitID.isEmpty, AdGroup.current.fullScreenGap != nil,
              ad == nil, !loading else { return }
        loading = true
        Task {
            // RevenueCat's load call, as in `AdBanner`: pass the delegate here, never set it on the ad.
            ad = try? await InterstitialAd.loadAndTrack(withAdUnitID: Self.unitID, request: Request(), placement: "between_puzzles",
                                                        fullScreenContentDelegate: self)
            loadedAt = .now
            loading = false
        }
    }

    /// Shows an ad if the group gets one now, and returns once it's closed (at once if there's none).
    func show(_ moment: AdGroup.Moment) async {
        load() // Drops a stale ad, and has one ready for next time.
        guard Ads.areOnNow, closed == nil, let ad, let top = Self.topController,
              AdGroup.current.allowsFullScreen(moment, sinceLast: lastShown.map { Date.now.timeIntervalSince($0) }) else { return }
        await withCheckedContinuation { done in
            closed = done
            ad.present(from: top)
        }
    }

    private func finish() {
        ad = nil
        closed?.resume()
        closed = nil
        load()
    }

    func adWillPresentFullScreenContent(_ ad: any FullScreenPresentingAd) {
        Metrics.track("ad_shown", ["placement": "between_puzzles"])
    }

    func adDidDismissFullScreenContent(_ ad: any FullScreenPresentingAd) {
        // The gap runs from the ad's end.
        lastShown = .now
        finish()
    }

    func ad(_ ad: any FullScreenPresentingAd, didFailToPresentFullScreenContentWithError error: any Error) { finish() }

    private static var topController: UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        var top = scenes.first { $0.activationState == .foregroundActive }?.keyWindow?.rootViewController
        while let next = top?.presentedViewController { top = next }
        return top
    }
}
#endif
