#if os(iOS)
import RevenueCat
import SwiftUI

/// Snowdoku Plus: the monthly or yearly subscription that removes the ads (`AdBanner`). iOS only, like the ads.
///
/// Sold through RevenueCat (project Snowdoku, entitlement `plus`, offering `default` with `$rc_monthly` and
/// `$rc_annual`); the products themselves (`net.snowskeleton.snowdoku.plus.monthly` / `.yearly`, group
/// Snowdoku Plus) live in App Store Connect. The SDK key comes from `project.yml` (`REVENUECAT_API_KEY`) via Info.plist.
@MainActor @Observable
final class Plus {
    static let shared = Plus()
    static let entitlement = "plus"
    /// Shown to subscribers on Home and in Settings.
    static let thanks: LocalizedStringKey = "Thank you for supporting Snowdoku :)"
    private static let activeKey = "plusActive"

    /// Whether Snowdoku Plus is sold at all. It was off for 0.1, the first App Store release; the subscriptions go to
    /// App Review with 0.2. While it's off, nothing in the app mentions Plus and RevenueCat never starts.
    static let isOffered = true

    /// Subscribed. Remembered between launches, so the banner doesn't flash in before RevenueCat answers.
    private(set) var isActive = Plus.isOffered && UserDefaults.standard.bool(forKey: activeKey)
    /// The plans on offer, once loaded: monthly, then yearly.
    private(set) var packages: [Package] = []
    /// The plans couldn't be loaded (offline, or the store has none).
    private(set) var loadFailed = false

    /// Off in tests (unit and UI), so RevenueCat never touches the network or the test's state, and while Plus
    /// isn't offered.
    static let isEnabled: Bool = {
        guard isOffered else { return false }
        let info = ProcessInfo.processInfo
        if info.environment["XCTestConfigurationFilePath"] != nil { return false }
        #if DEBUG
        if info.environment["SNOWDOKU_NO_ANIMATIONS"] != nil { return false }
        #endif
        return true
    }()

    /// Just after launch (the window's first `.task`, so it stays off the first frame): configures
    /// RevenueCat and follows the subscription from then on. Anything that needs RevenueCat sooner
    /// calls it first; it runs once.
    func start() {
        guard Self.isEnabled, !Purchases.isConfigured else { return }
        let key = Bundle.main.object(forInfoDictionaryKey: "SnowdokuRevenueCatKey") as? String ?? ""
        Purchases.logLevel = .warn
        Purchases.configure(withAPIKey: key)
        // Which Apple Ads campaign and keyword an install came from, if any. Apple's token for this needs no
        // tracking permission; RevenueCat sends it once per install.
        Purchases.shared.attribution.enableAdServicesAttributionTokenCollection()
        // So RevenueCat can compare ad income and subscriptions between the ad groups.
        Purchases.shared.attribution.setAttributes(["ad_group": AdGroup.current.rawValue])
        // The stream only repeats what RevenueCat already knows; on a first launch that's nothing, so ask too.
        Task { await refresh() }
        Task {
            for await info in Purchases.shared.customerInfoStream { update(info) }
        }
    }

    /// Asks RevenueCat for the current subscription (its cache when fresh). Offline, the remembered answer stands.
    func refresh() async {
        guard Self.isEnabled, Purchases.isConfigured,
              let info = try? await Purchases.shared.customerInfo() else { return }
        update(info)
    }

    func loadPackages() async {
        guard Self.isEnabled else { return }
        start()
        do {
            let offering = try await Purchases.shared.offerings().current
            packages = (offering?.availablePackages ?? []).sorted { Self.months($0) < Self.months($1) }
            loadFailed = packages.isEmpty
        } catch {
            loadFailed = true
        }
    }

    /// Returns false if the player cancelled Apple's sheet.
    @discardableResult
    func buy(_ package: Package) async throws -> Bool {
        start()
        let result = try await Purchases.shared.purchase(package: package)
        update(result.customerInfo)
        if !result.userCancelled && isActive { Metrics.plusSubscribed(yearly: Self.months(package) >= 12) }
        return !result.userCancelled
    }

    func restore() async throws {
        start()
        update(try await Purchases.shared.restorePurchases())
    }

    private func update(_ info: CustomerInfo) {
        isActive = info.entitlements[Self.entitlement]?.isActive == true
        UserDefaults.standard.set(isActive, forKey: Self.activeKey)
    }

    /// A plan's length in months, for ordering and for the yearly plan's saving.
    static func months(_ package: Package) -> Int {
        guard let period = package.storeProduct.subscriptionPeriod else { return 0 }
        switch period.unit {
        case .day, .week: return 0
        case .month: return period.value
        case .year: return period.value * 12
        }
    }
}
#endif
