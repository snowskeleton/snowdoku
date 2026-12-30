#if os(iOS)
import AppTrackingTransparency
import GoogleMobileAds
import SwiftUI
import UserMessagingPlatform

/// Google AdMob: the banners (`AdBanner`) and full-screen ads (`FullScreenAds`). How many an install gets is its
/// `AdGroup`. iOS only; the Mac has no ads.
///
/// Nothing happens at launch: the first puzzle's banner runs `prepare()`, which asks Google's consent form
/// where the law needs one (EU, UK), then Apple's tracking prompt, then starts the SDK. Ads show only once
/// `canShow` is set. The IDs come from `project.yml` (`GAD_APP_ID`, `AD_BANNER_UNIT_ID`) via Info.plist.
@MainActor @Observable
final class Ads {
    static let shared = Ads()

    /// Consent is settled and the SDK started: banners may load.
    private(set) var canShow = false
    /// Google's form for changing consent applies here (EU, UK); Settings → Analytics offers it.
    private(set) var privacyOptionsRequired = false
    private var preparing = false

    /// Off in tests (unit and UI) and with `-noAds`, so no prompts or network traffic get in their way.
    static let isEnabled: Bool = {
        let info = ProcessInfo.processInfo
        if info.environment["XCTestConfigurationFilePath"] != nil { return false }
        #if DEBUG
        if info.environment["SNOWDOKU_NO_ANIMATIONS"] != nil || info.arguments.contains("-noAds") { return false }
        #endif
        return true
    }()

    /// Settings → Ads (`AdsToggle`): someone who doesn't have to see ads may turn them back on. Off by default.
    static let showsKey = "showAds"
    /// Snowdoku Plus or a gift link: the Ads switch is theirs to use. For everyone else it's on and locked.
    static var isUnlocked: Bool { Plus.shared.isActive || Gift.shared.isActive }

    /// Whether ads are on, given the switch's stored value, which counts only once it's unlocked.
    nonisolated static func areOn(unlocked: Bool, wanted: Bool) -> Bool { !unlocked || wanted }

    /// Whether this player gets ads right now, for code outside views.
    static var areOnNow: Bool {
        isEnabled && areOn(unlocked: isUnlocked, wanted: UserDefaults.standard.bool(forKey: showsKey))
    }

    /// Set once a puzzle's banner has been through `prepare()`. The banners outside puzzles wait for it, so every
    /// `AdGroup` gets the consent and tracking prompts at the same point, never over the introduction.
    static let askedKey = "adsAsked"

    #if DEBUG
    /// `-adPlaceholders`: gray boxes for banners, to check layouts where ads don't load.
    static let usesPlaceholders = ProcessInfo.processInfo.arguments.contains("-adPlaceholders")
    #endif

    static let bannerUnitID = Bundle.main.object(forInfoDictionaryKey: "SnowdokuBannerUnitID") as? String ?? ""
    /// The banners outside puzzles have a unit of their own, so AdMob reports them apart.
    static let browseBannerUnitID = Bundle.main.object(forInfoDictionaryKey: "SnowdokuBrowseBannerUnitID") as? String ?? ""

    func prepare() async {
        guard Self.isEnabled, !preparing else { return }
        preparing = true
        let consent = ConsentInformation.shared
        await withCheckedContinuation { (done: CheckedContinuation<Void, Never>) in
            consent.requestConsentInfoUpdate(with: RequestParameters()) { _ in done.resume() }
        }
        try? await ConsentForm.loadAndPresentIfRequired(from: nil)
        privacyOptionsRequired = consent.privacyOptionsRequirementStatus == .required
        if ATTrackingManager.trackingAuthorizationStatus == .notDetermined {
            _ = await ATTrackingManager.requestTrackingAuthorization()
        }
        UserDefaults.standard.set(true, forKey: Self.askedKey)
        // Consent from an earlier launch counts even if this launch's update failed (offline). Without
        // it, the next banner to appear asks again.
        guard consent.canRequestAds else { preparing = false; return }
        await MobileAds.shared.start()
        canShow = true
        FullScreenAds.shared.load()
    }

    /// Google's form for changing ad consent.
    func showPrivacyOptions() async {
        try? await ConsentForm.presentPrivacyOptionsForm(from: nil)
    }
}
#endif
