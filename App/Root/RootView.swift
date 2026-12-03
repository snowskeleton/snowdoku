import SwiftUI
import SudokuCore

/// One window: its own game and tab selection, sharing app-wide statistics.
struct RootView: View {
    @Environment(\.scenePhase) private var scenePhase
    @State private var store: GameStore
    @State private var tab: AppTab = .play
    @State private var techniquePath: [Technique] = []
    @State private var playPath: [PlayRoute] = []
    @State private var showIntro = SmartEntryIntroView.showsAtLaunch
    @State private var settingsNav = SettingsNavigation.shared
    #if os(macOS)
    @Environment(\.openSettings) private var openSettings
    #endif

    init(stats: StatsStore, campaign: CampaignProgress) {
        _store = State(initialValue: GameStore(stats: stats, campaign: campaign))
    }

    var body: some View {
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
        // A tab bar on iPhone, a collapsible sidebar on iPad and Mac.
        .tabViewStyle(.sidebarAdaptable)
        // Leaving the board (back button or swipe) pauses and saves.
        .onChange(of: store.isPlaying) { _, playing in
            if playing {
                // A drill or practice puzzle from a technique page starts here from another tab.
                inPlayTab {
                    // Playing from a lesson or an import replaces it, so leaving the board goes back
                    // to the chapter, or Home.
                    if case .lesson = playPath.last { playPath.removeLast() }
                    if playPath.last == .importPuzzle { playPath.removeLast() }
                    if playPath.last != .game { playPath.append(.game) }
                }
            } else {
                if playPath.last == .game { playPath.removeLast() }
                store.leaveGame()
            }
        }
        // A Game Center activity: open its chapter, or start today's daily.
        .onChange(of: GameCenter.shared.requestedActivity) { _, activity in
            guard let activity else { return }
            GameCenter.shared.requestedActivity = nil
            switch activity {
            case .chapter(let id): inPlayTab { playPath = [.campaign, .chapter(id)] }
            case .daily: tab = .play; Task { await store.daily() }
            }
        }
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
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
            }
        }
        .alert("Hmm", item: $store.errorMessage) { _ in } message: { Text($0) }
        // The Smart Entry introduction, once, on first launch.
        #if os(iOS)
        .fullScreenCover(isPresented: $showIntro, onDismiss: markIntroSeen) { SmartEntryIntroView(onCustomize: customizeSmartEntry) }
        #else
        .sheet(isPresented: $showIntro, onDismiss: markIntroSeen) { SmartEntryIntroView(onCustomize: customizeSmartEntry) }
        #endif
        .environment(store)
        #if DEBUG
        .task {
            let args = ProcessInfo.processInfo.arguments
            if args.contains("-statsTab") { tab = .statistics }
            if args.contains("-techniquesTab") { tab = .techniques }
            #if os(iOS)
            if args.contains("-whatsNew") || args.contains("-smartEntryPage") { tab = .settings }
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
            // Only a game on screen has anything new to save; saving one left at Home would
            // mark it most recent and could overwrite another window's copy of it.
            guard store.isPlaying else { if phase == .active { store.reloadSaved() }; return }
            if phase == .active { store.game?.resumeClock() } else { store.game?.pauseClock(); store.save() }
        }
    }

    /// Shows the Play tab, then changes its path. Switching tabs and changing the newly selected
    /// tab's path in the same update traps on the Mac (`NavigationColumnState.boundPathChange`, in
    /// the sidebar's detail column, which is still bound to the old tab's stack), so when the tab
    /// changes, the path waits for the next turn of the main run loop.
    func inPlayTab(_ change: @escaping @MainActor @Sendable () -> Void) {
        guard tab != .play else { change(); return }
        tab = .play
        DispatchQueue.main.async(execute: change)
    }

    /// The introduction's Customize button: open Settings → Smart Grid → Smart Entry.
    func customizeSmartEntry() {
        settingsNav.path = [.smartGrid, .smartEntry]
        #if os(iOS)
        tab = .settings
        #else
        openSettings()
        #endif
    }

    func markIntroSeen() { UserDefaults.standard.set(true, forKey: SmartEntryIntroView.seenKey) }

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
