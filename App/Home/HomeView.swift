import SwiftUI
import SudokuCore

/// The Play tab: Continue (or a new player's Start), the daily, the campaign (Lessons), free play (Open Play) and import.
struct HomeView: View {
    @Environment(GameStore.self) private var store
    @Environment(StatsStore.self) private var stats
    @Environment(CampaignProgress.self) private var campaign

    var body: some View {
        GlassPage {
            #if os(iOS)
            if Plus.shared.isActive {
                Text(Plus.thanks)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 4)
            }
            #endif
            if let action = store.continueAction {
                Button { Task { await store.performContinue() } } label: {
                    TileLabel(title: "Continue", subtitle: subtitle(action), icon: "play.fill")
                }
                .buttonStyle(GlassTileStyle(prominent: true))
                .accessibilityIdentifier("continue")
            }
            if let action = store.startAction {
                Button { Task { await store.perform(action) } } label: {
                    TileLabel(title: "Start", subtitle: startSubtitle(action), icon: "play.fill")
                }
                .buttonStyle(GlassTileStyle(prominent: true))
                .accessibilityIdentifier("start")
            }
            Button(action: startDaily) {
                TileLabel(title: "Daily", subtitle: dailySubtitle, icon: stats.dailyDone ? "checkmark.circle.fill" : "calendar",
                          iconColor: stats.dailyDone ? .green : nil)
            }
            if let g = store.yesterdaysDaily {
                Button { store.continueGame(g.record.slot) } label: {
                    TileLabel(title: "Yesterday", subtitle: "\(g.record.difficulty.name) · \(formatTime(g.record.elapsed))", icon: "calendar")
                }
            }
            NavigationLink(value: PlayRoute.campaign) {
                TileLabel(title: "Lessons", subtitle: campaignSubtitle, icon: "map", chevron: true)
            }
            NavigationLink(value: PlayRoute.freePlay) {
                TileLabel(title: "Open Play", icon: "square.grid.3x3", chevron: true)
            }
            NavigationLink(value: PlayRoute.importPuzzle) {
                TileLabel(title: "Import", icon: "camera", chevron: true)
            }
            .accessibilityIdentifier("importPuzzle")
        }
        .buttonStyle(GlassTileStyle())
        .navigationTitle("Snowdoku")
        .browseBanner("home_banner")
        .toolbar {
            if GameCenter.shared.isAuthenticated {
                ToolbarItem(placement: .primaryAction) {
                    Button("Game Center", systemImage: "gamecontroller", action: GameCenter.shared.openDashboard)
                        .accessibilityIdentifier("gameCenter")
                }
            }
        }
        .onAppear { store.reloadSaved() }
    }

    func subtitle(_ a: GameStore.ContinueAction) -> String {
        switch a {
        case .resume(let s): "\(s.title) · \(formatTime(s.record.elapsed))"
        case .campaign(let ch, let step): "\(ch.title) · \(ch.title(for: step))"
        case .newGame(let l): "\(l.name) · new game"
        case .newGameAll(let d): "All \(d.name) · new game"
        }
    }

    func startSubtitle(_ a: GameStore.ContinueAction) -> String {
        if case .newGame(let l) = a { return l.name }
        return subtitle(a)
    }

    var campaignSubtitle: String {
        let done = campaign.completedChapters
        if done == 0 { return "Learn to solve, step by step" }
        return "\(done) of \(CampaignChapter.all.count)"
    }

    var dailySubtitle: String {
        let level = DailySchedule.difficulty().name
        let streak = DailyStreaks.current(stats.stats.dailyCompleted)
        return streak > 0 ? "\(level) · \(streak)-day streak" : level
    }

    func startDaily() {
        Task { await store.daily() }
    }
}
