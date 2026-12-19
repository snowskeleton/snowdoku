import SwiftUI
import SudokuCore

/// The Play tab: Continue, the daily, the campaign (Lessons), free play (General) and import.
struct HomeView: View {
    @Environment(GameStore.self) private var store
    @Environment(StatsStore.self) private var stats
    @Environment(CampaignProgress.self) private var campaign

    var body: some View {
        List {
            #if os(iOS)
            if Plus.shared.isActive {
                Section {} header: {
                    Text(Plus.thanks)
                        .font(.subheadline)
                        .textCase(nil)
                }
            }
            #endif
            if let action = store.continueAction {
                Section {
                    Button { Task { await store.performContinue() } } label: {
                        Label {
                            VStack(alignment: .leading) {
                                Text("Continue").font(.headline)
                                Text(subtitle(action)).font(.subheadline).foregroundStyle(.secondary)
                            }
                        } icon: {
                            Image(systemName: "play.fill")
                        }
                    }
                    .accessibilityIdentifier("continue")
                }
            }

            // Each way to play is its own section, like Continue above them.
            Section {
                Button(action: startDaily) {
                    Label {
                        VStack(alignment: .leading) {
                            Text("Daily").font(.headline)
                            Text(dailySubtitle).font(.subheadline).foregroundStyle(.secondary)
                        }
                    } icon: {
                        Image(systemName: stats.dailyDone ? "checkmark.circle.fill" : "calendar")
                            .foregroundStyle(stats.dailyDone ? .green : .accentColor)
                    }
                }
            }
            Section {
                NavigationLink(value: PlayRoute.campaign) {
                    Label {
                        VStack(alignment: .leading) {
                            Text("Lessons").font(.headline)
                            Text(campaignSubtitle).font(.subheadline).foregroundStyle(.secondary)
                        }
                    } icon: {
                        Image(systemName: "map")
                    }
                }
            }
            Section {
                NavigationLink(value: PlayRoute.freePlay) {
                    Label {
                        Text("General").font(.headline)
                    } icon: {
                        Image(systemName: "square.grid.3x3")
                    }
                }
            }
            Section {
                NavigationLink(value: PlayRoute.importPuzzle) {
                    Label {
                        VStack(alignment: .leading) {
                            Text("Import").font(.headline)
                            Text("From a photo or screenshot").font(.subheadline).foregroundStyle(.secondary)
                        }
                    } icon: {
                        Image(systemName: "camera")
                    }
                }
                .accessibilityIdentifier("importPuzzle")
            }
        }
        .navigationTitle("Snowdoku")
        .onAppear {
            store.reloadSaved()
            GameCenter.shared.showAccessPoint(true)
        }
        .onDisappear { GameCenter.shared.showAccessPoint(false) }
        .onChange(of: GameCenter.shared.isAuthenticated) { _, _ in GameCenter.shared.showAccessPoint(true) }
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
