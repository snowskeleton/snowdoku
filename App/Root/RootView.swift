import SwiftUI
import SudokuCore

/// One window: its own game and tab selection, sharing app-wide statistics. Its store comes from
/// `WindowRoot`, made once per window.
struct RootView: View {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(StatsStore.self) private var stats
    @Bindable var store: GameStore
    @State private var tab: AppTab = .play
    @State private var techniquePath: [Technique] = []
    @State private var playPath: [PlayRoute] = []
    @AppStorage(Onboarding.doneKey) private var onboardingDone = false
    @State private var settingsNav = SettingsNavigation.shared
    @State private var reminders = Reminders.shared
    #if os(macOS)
    /// True while this window is key or main and the app is active: a window behind
    /// another app's, or behind another Snowdoku window, stops its clock.
    @Environment(\.appearsActive) private var appearsActive
    #endif

    /// The introduction, until it's been finished; then the app.
    var body: some View {
        Group {
            if onboardingDone || Onboarding.isSkipped {
                tabs
            } else {
                OnboardingView { withAnimation { onboardingDone = true } }
            }
        }
        // Shown again from Settings: leave any game, and come back to Home.
        .onChange(of: onboardingDone) { _, done in
            guard !done else { return }
            if store.isPlaying { store.leaveGame() }
            tab = .play
            playPath = []
            settingsNav.path = []
        }
    }

    var tabs: some View {
        TabView(selection: $tab) {
            Tab("Play", systemImage: "square.grid.3x3", value: .play) {
                NavigationStack(path: $playPath) {
                    HomeView()
                        .navigationDestination(for: PlayRoute.self, destination: playDestination)
                }
            }
            Tab("Techniques", systemImage: "book", value: .techniques) {
                NavigationStack(path: $techniquePath) { TechniqueLibraryView() }
            }
            Tab("Statistics", systemImage: "chart.bar", value: .statistics) {
                NavigationStack { StatsView() }
            }
            #if os(iOS)
            // On the Mac, settings live in the standard Settings window (Command-comma).
            Tab("Settings", systemImage: "gear", value: .settings) {
                NavigationStack(path: $settingsNav.path) { SettingsView() }
            }
            #endif
        }
        // A tab bar on iPhone, a collapsible sidebar on iPad, tabs in the toolbar on the Mac.
        #if os(macOS)
        // Not the sidebar: on the Mac it keeps one navigation state for every tab and compares a
        // stack's new path with the last tab's, so pushing a `PlayRoute` after showing the
        // `[Technique]` stack (or Statistics' untyped one) trapped with
        // `AnyNavigationPath.Error.comparisonTypeMismatch`: starting a game after visiting any other
        // tab crashed. Neither matching path types nor rebuilding the tab view per tab got around it.
        .tabViewStyle(.tabBarOnly)
        #else
        .tabViewStyle(.sidebarAdaptable)
        .tabBarMinimizesOnScroll()
        #endif
        // Leaving the board (back button or swipe) pauses and saves.
        .onChange(of: store.isPlaying) { _, playing in
            if playing {
                tab = .play
                // Playing from a lesson or an import replaces it, so leaving the board goes back
                // to the chapter, or Home.
                if case .lesson = playPath.last { playPath.removeLast() }
                if playPath.last == .importPuzzle { playPath.removeLast() }
                if playPath.last != .game { playPath.append(.game) }
            } else {
                if playPath.last == .game { playPath.removeLast() }
                store.leaveGame()
                let left = store.game
                Task {
                    await AdBreak.movingOn(from: left)
                    // Not if they've already started something else.
                    if !store.isPlaying { await Reminders.shared.puzzleLeft(left) }
                }
            }
        }
        // Also when a drill takes over from a game already on the board.
        .onChange(of: store.opened) { tab = .play }
        // The board is on the Play tab: its clock stops while another one shows.
        .onChange(of: tab) { _, tab in
            guard store.isPlaying else { return }
            if tab == .play { store.game?.release(.otherTab) } else { store.game?.hold(.otherTab) }
        }
        // A Game Center activity: open its chapter, or start today's daily.
        .onChange(of: GameCenter.shared.requestedActivity) { _, activity in
            guard let activity else { return }
            GameCenter.shared.requestedActivity = nil
            switch activity {
            case .chapter(let id): tab = .play; playPath = [.campaign, .chapter(id)]
            case .daily: tab = .play; Task { await store.daily() }
            }
        }
        // A tapped reminder, which may also be what launched the app: today's daily, or Home if it's solved.
        .onChange(of: reminders.wantsDaily, initial: true) { _, wanted in
            guard wanted, reminders.takeOpenRequest() else { return }
            tab = .play
            if !stats.dailyDone { Task { await store.daily() } }
        }
        .sheet(isPresented: $reminders.isOffering) { ReminderOfferView() }
        // The back button or a swipe popped the board.
        .onChange(of: playPath) { _, path in
            if path.last != .game && store.isPlaying { store.isPlaying = false }
        }
        // Generation can start from Play or Techniques, so block the whole app while it runs.
        .disabled(store.generating != nil)
        .overlay {
            if let msg = store.generating {
                ProgressView(msg)
                    .padding(24)
                    .glassCard()
            }
        }
        .alert("Hmm", item: $store.errorMessage) { _ in } message: { Text($0) }
        .environment(store)
        #if DEBUG
        .task {
            let args = ProcessInfo.processInfo.arguments
            if args.contains("-statsTab") { tab = .statistics }
            if args.contains("-techniquesTab") { tab = .techniques }
            #if os(iOS)
            if args.contains("-whatsNew") || args.contains("-smartEntryPage") || args.contains("-plusPage") || args.contains("-reportDataPage") || args.contains("-settingsPage") { tab = .settings }
            #endif
            if let i = args.firstIndex(of: "-technique"), i + 1 < args.count, let t = Technique(rawValue: args[i + 1]) {
                tab = .techniques
                techniquePath = [t]
                // `-startDrill`: then press the page's drill button, as a player would.
                if args.contains("-startDrill") {
                    try? await Task.sleep(for: .seconds(1))
                    await store.drill(t)
                }
            }
            if let i = args.firstIndex(of: "-campaignPath") {
                playPath = [.campaign]
                if i + 1 < args.count, CampaignChapter.named(args[i + 1]) != nil { playPath.append(.chapter(args[i + 1])) }
            }
            // `-freePlay [tier]`: the Open Play page, or a tier's levels.
            if let i = args.firstIndex(of: "-freePlay") {
                playPath = [.freePlay]
                if i + 1 < args.count, let d = Difficulty.allCases.first(where: { $0.name.lowercased() == args[i + 1] }) {
                    playPath.append(.freePlayTier(d))
                }
            }
            if args.contains("-reminderOffer") { reminders.offer() }
            if args.contains("-dumpLessons") { LessonDump.run() }
            if args.contains("-importPage") || args.contains("-importImage") { playPath = [.importPuzzle] }
            // `-lesson <chapterId>`: open a chapter's lesson.
            if let i = args.firstIndex(of: "-lesson"), i + 1 < args.count, CampaignChapter.named(args[i + 1]) != nil {
                playPath = [.campaign, .chapter(args[i + 1]), .lesson(args[i + 1])]
            }
            await store.applyDebugArguments()
        }
        #endif
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { stats.uploadReports() }
            // Only a game on screen has anything new to save; saving one left at Home would
            // mark it most recent and could overwrite another window's copy of it.
            guard store.isPlaying else { if phase == .active { store.reloadSaved() }; return }
            if phase == .active { store.game?.resumeClock() } else { store.game?.pauseClock(); store.save() }
        }
        #if os(macOS)
        .onAppear { store.isWindowFocused = appearsActive }
        .onChange(of: appearsActive) { _, active in store.isWindowFocused = active }
        #endif
    }

    @ViewBuilder func playDestination(_ route: PlayRoute) -> some View {
        switch route {
        case .campaign: CampaignView()
        case .chapter(let id): if let ch = CampaignChapter.named(id) { ChapterView(chapter: ch) }
        case .lesson(let id): if let ch = CampaignChapter.named(id) { LessonView(chapter: ch) }
        case .freePlay: FreePlayView()
        case .freePlayTier(let d): FreePlayLevelsView(tier: d)
        case .importPuzzle: ImportView()
        case .game:
            if let game = store.game {
                GameView(game: game)
                    #if os(iOS)
                    .toolbarVisibility(.hidden, for: .tabBar)
                    #endif
            }
        }
    }
}
