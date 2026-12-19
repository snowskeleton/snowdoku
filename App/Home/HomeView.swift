import SwiftUI
import SudokuCore

/// The Play tab: Continue, the daily, the campaign (Lessons), free play (General) and import.
struct HomeView: View {
    @Environment(GameStore.self) private var store
    @Environment(StatsStore.self) private var stats
    @Environment(CampaignProgress.self) private var campaign

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                #if os(iOS)
                if Plus.shared.isActive {
                    Text(Plus.thanks)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 4)
                }
                #endif
                if let action = store.continueAction {
                    Button { Task { await store.performContinue() } } label: {
                        tile("Continue", subtitle(action), icon: "play.fill")
                    }
                    .buttonStyle(HomeTileStyle(prominent: true))
                    .accessibilityIdentifier("continue")
                }
                Button(action: startDaily) {
                    tile("Daily", dailySubtitle, icon: stats.dailyDone ? "checkmark.circle.fill" : "calendar",
                         iconColor: stats.dailyDone ? .green : .accentColor)
                }
                NavigationLink(value: PlayRoute.campaign) {
                    tile("Lessons", campaignSubtitle, icon: "map", chevron: true)
                }
                NavigationLink(value: PlayRoute.freePlay) {
                    tile("General", nil, icon: "square.grid.3x3", chevron: true)
                }
                NavigationLink(value: PlayRoute.importPuzzle) {
                    tile("Import", nil, icon: "camera", chevron: true)
                }
                .accessibilityIdentifier("importPuzzle")
            }
            .buttonStyle(HomeTileStyle())
            .labelStyle(HomeRowLabelStyle())
            .glassGroup()
            .padding()
            .frame(maxWidth: 600)
            .frame(maxWidth: .infinity)
        }
        .background { HomeBackground() }
        .navigationTitle("Snowdoku")
        .onAppear {
            store.reloadSaved()
            GameCenter.shared.showAccessPoint(true)
        }
        .onDisappear { GameCenter.shared.showAccessPoint(false) }
        .onChange(of: GameCenter.shared.isAuthenticated) { _, _ in GameCenter.shared.showAccessPoint(true) }
    }

    /// A tile's insides: icon, name, an optional line under it, and a chevron for a page.
    func tile(_ title: String, _ subtitle: String?, icon: String, iconColor: Color? = nil, chevron: Bool = false) -> some View {
        HStack {
            Label {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.headline)
                    if let subtitle {
                        Text(subtitle).font(.subheadline).opacity(0.75)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } icon: {
                Image(systemName: icon)
                    .font(.title3)
                    .foregroundStyle(iconColor.map(AnyShapeStyle.init) ?? AnyShapeStyle(.tint))
            }
            if chevron {
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
        }
    }

    func subtitle(_ a: GameStore.ContinueAction) -> String {
        switch a {
        case .resume(let s): "\(s.title) · \(formatTime(s.record.elapsed))"
        case .campaign(let ch, let step): "\(ch.title) · \(ch.title(for: step))"
        case .newGame(let l): "\(l.name) · new game"
        case .newGameAll(let d): "All \(d.name) · new game"
        }
    }

    var campaignSubtitle: String {
        let done = campaign.completedChapters
        if done == 0 { return "Learn to solve, step by step" }
        return "\(done) of \(CampaignChapter.all.count)"
    }

    var dailySubtitle: String {
        let level = DailySchedule.difficulty().name
        return stats.stats.streak > 0 ? "\(level) · \(stats.stats.streak)-day streak" : level
    }

    func startDaily() {
        Task { await store.daily() }
    }
}
