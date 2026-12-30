import SwiftUI
import SudokuCore

struct StatsView: View {
    @Environment(StatsStore.self) private var store
    #if DEBUG
    @State private var debugDetail: Difficulty?
    #endif

    private var stats: Stats { store.stats }
    private var played: [Difficulty] {
        Difficulty.allCases.filter { (stats.started[$0] ?? 0) > 0 || (stats.completed[$0] ?? 0) > 0 }
    }

    var body: some View {
        GlassPage(spacing: 24) {
            if !store.isEmpty {
                SummaryTiles {
                    SummaryTile(title: "Solved", value: stats.completed.values.reduce(0, +).formatted(),
                                systemImage: "checkmark.circle")
                    SummaryTile(title: "Time played", value: formatTime(stats.totalTime.values.reduce(0, +)),
                                systemImage: "clock")
                    SummaryTile(title: "Daily streak", value: DailyStreaks.current(stats.dailyCompleted).formatted(),
                                systemImage: "flame")
                    SummaryTile(title: "Longest streak", value: DailyStreaks.longest(stats.dailyCompleted).formatted(),
                                systemImage: "trophy")
                }
                GlassSection(title: "Daily puzzles") {
                    DailyHeatmap(solved: stats.dailyCompleted).glassRow()
                    LabeledContent("Solved", value: stats.dailyCompleted.count, format: .number).glassRow()
                }
            }
            if !played.isEmpty {
                GlassSection(title: "By difficulty") {
                    DifficultyChart(stats: stats).glassRow()
                    ForEach(played, id: \.self) { d in
                        NavigationLink(value: d) {
                            LabeledContent(d.name) {
                                Text("\(stats.completed[d] ?? 0) of \(stats.started[d] ?? 0)")
                            }
                        }
                        .buttonStyle(GlassRowStyle(chevron: true))
                    }
                }
            }
            if !stats.solves.isEmpty {
                GlassSection(title: "Hardest technique needed") {
                    TechniqueBreakdown(solves: stats.solves)
                        .buttonStyle(GlassRowStyle(chevron: true))
                }
            }
            TechniqueSkillSections(skills: stats.skills)
        }
        .overlay {
            if store.isEmpty {
                ContentUnavailableView(
                    "No games yet",
                    systemImage: "chart.bar",
                    description: Text("Solve a puzzle to see your stats.")
                )
            }
        }
        .navigationTitle("Statistics")
        .browseBanner("statistics_banner")
        .navigationDestination(for: Difficulty.self) { DifficultyStatsView(difficulty: $0) }
        .navigationDestination(for: Technique.self, destination: { TechniqueDetailView(technique: $0) })
        #if DEBUG
        .navigationDestination(item: $debugDetail) { DifficultyStatsView(difficulty: $0) }
        .task {
            let args = ProcessInfo.processInfo.arguments
            try? await Task.sleep(for: .milliseconds(600))
            if let i = args.firstIndex(of: "-statsDetail"), i + 1 < args.count {
                debugDetail = Difficulty.allCases.first { $0.name.lowercased() == args[i + 1] }
            }
        }
        #endif
    }
}
