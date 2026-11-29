import SwiftUI

@main
struct SnowdokuApp: App {
    @State private var stats = StatsStore()
    @State private var campaign = CampaignProgress()

    init() {
        Prefs.migrate()
        #if DEBUG && os(iOS)
        if Self.noAnimations { UIView.setAnimationsEnabled(false) }
        #endif
    }

    /// UI tests set `SNOWDOKU_NO_ANIMATIONS` (or pass `-noAnimations`) so nothing waits on a
    /// transition to settle. DEBUG only.
    static let noAnimations: Bool = {
        #if DEBUG
        ProcessInfo.processInfo.environment["SNOWDOKU_NO_ANIMATIONS"] != nil
            || ProcessInfo.processInfo.arguments.contains("-noAnimations")
        #else
        false
        #endif
    }()

    var body: some Scene {
        WindowGroup {
            RootView(stats: stats, campaign: campaign)
                .environment(stats)
                .environment(campaign)
                .transaction { if Self.noAnimations { $0.animation = nil; $0.disablesAnimations = true } }
                .task { GameCenter.shared.start(campaign: campaign, stats: stats) }
        }
        #if os(macOS)
        .defaultSize(width: 900, height: 900)
        #endif

        #if os(macOS)
        Settings {
            // A stack so the Smart Grid link can open its page in the Settings window.
            NavigationStack { SettingsView() }
                .frame(width: 460, height: 620)
        }
        #endif
    }
}
