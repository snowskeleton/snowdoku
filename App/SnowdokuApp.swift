import SwiftUI

@main
struct SnowdokuApp: App {
    @State private var stats: StatsStore
    @State private var campaign = CampaignProgress()
    @AppStorage("appearance") private var appearance: Appearance = .system

    init() {
        #if os(iOS)
        // Before `Prefs.migrate`, which marks the install as launched.
        AdGroup.assign(isNew: AdGroup.isNewInstall())
        #endif
        Prefs.migrate()
        #if DEBUG
        Onboarding.applyDebugArguments()
        #endif
        let stats = StatsStore()
        _stats = State(initialValue: stats)
        Reminders.shared.start(stats: stats)
        Metrics.start()
        ReportAdmin.shared.start()
        #if DEBUG
        // UI tests (`SNOWDOKU_CLASSIC_PADS`) default to the pads without Smart Entry and to Manual notes,
        // so the Digits / Notes / Center switch and the notes pad are there, and without notes marked as
        // mistakes or skipped (most tests note digits freely and compare exact labels). They go in the argument
        // domain, over whatever an earlier test saved, but under the test's own launch arguments.
        if ProcessInfo.processInfo.environment["SNOWDOKU_CLASSIC_PADS"] != nil {
            let d = UserDefaults.standard, name = UserDefaults.argumentDomain
            let args = d.volatileDomain(forName: name)
            let classic: [String: Any] = ["smartEntry": false, "noteNotation": NoteNotation.manual.rawValue, "showNoteMistakes": false,
                                         "smartEntrySkipsClashes": false]
            d.setVolatileDomain(classic.merging(args) { _, own in own }, forName: name)
        }
        #endif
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

    #if os(iOS)
    private var giftNoticeShown: Binding<Bool> {
        Binding { Gift.shared.notice != nil } set: { if !$0 { Gift.shared.notice = nil } }
    }
    #endif

    var body: some Scene {
        WindowGroup {
            WindowRoot(stats: stats, campaign: campaign)
                .environment(stats)
                .environment(campaign)
                .transaction { if Self.noAnimations { $0.animation = nil; $0.disablesAnimations = true } }
                .task { GameCenter.shared.start(campaign: campaign, stats: stats) }
                #if os(iOS)
                .task { Plus.shared.start() }
                // Gift links (`Gift`): no ads, no subscription. Universal links and snowdoku:// both arrive here.
                .task { await Gift.shared.refresh() }
                .onOpenURL { Gift.shared.open($0) }
                .alert(Gift.shared.notice?.title ?? "", isPresented: giftNoticeShown) {
                    Button("OK") {}
                } message: {
                    Text(Gift.shared.notice?.message ?? "")
                }
                #endif
                .themed()
                .preferredColorScheme(appearance.colorScheme)
        }
        #if os(macOS)
        .defaultSize(width: 900, height: 900)
        #endif

        #if os(macOS)
        Settings {
            // A stack so the category links can open their pages in the Settings window.
            SettingsWindow()
                .frame(width: 460, height: 620)
                .themed()
                .preferredColorScheme(appearance.colorScheme)
        }
        #endif
    }
}

#if os(macOS)
/// The Settings window's stack, on the shared path so other screens can open a page.
struct SettingsWindow: View {
    @State private var nav = SettingsNavigation.shared
    var body: some View {
        NavigationStack(path: $nav.path) { SettingsView() }
    }
}
#endif
