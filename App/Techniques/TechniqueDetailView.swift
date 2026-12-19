import SwiftUI
import SudokuCore

struct TechniqueDetailView: View {
    let technique: Technique
    /// Off when opened from a hint mid-game, where starting another game would be a surprise.
    var showsPractice = true
    @Environment(GameStore.self) private var store

    var body: some View {
        GlassPage(spacing: 24) {
            GlassSection {
                Text(technique.summary).font(.headline).glassRow()
                LabeledContent("Difficulty", value: technique.difficulty.name).glassRow()
                LabeledContent("Category", value: technique.category.name).glassRow()
                if technique.assumesUniqueness {
                    Text("Assumes one solution.").font(.footnote).foregroundStyle(.secondary).glassRow()
                }
            }
            if let chapter = CampaignChapter.teaching(technique) {
                GlassSection(footer: "A lesson with pictures.") {
                    NavigationLink {
                        LessonView(chapter: chapter, focus: technique, showsPlay: false)
                    } label: {
                        Label("Lesson", systemImage: "book")
                    }
                    .buttonStyle(GlassRowStyle(chevron: true))
                }
            } else {
                GlassSection(title: "How it works") {
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(Array(technique.guide.enumerated()), id: \.offset) { _, paragraph in
                            Text(LocalizedStringKey(paragraph))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .glassRow()
                }
            }
            if let drill = DrillBank.example(for: technique) {
                GlassSection(title: "Example") {
                    TechniqueExample(drill: drill).glassRow()
                }
            }
            if showsPractice { practice }
        }
        .navigationTitle(technique.name)
        .onAppear { Metrics.techniqueOpened(technique) }
    }

    /// Ways to practice: split-out tiles, like Home's, side by side when they fit.
    var practice: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Practice")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 16)
                .accessibilityAddTraits(.isHeader)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) { practiceTiles }
                VStack(spacing: 12) { practiceTiles }
            }
            .buttonStyle(GlassTileStyle())
        }
    }

    @ViewBuilder var practiceTiles: some View {
        if DrillBank.hasDrills(for: technique) {
            Button(action: drill) { TileLabel(title: "Drill", icon: "scope").fixedSize() }
        }
        Button(action: practicePuzzle) { TileLabel(title: "Puzzle", icon: "graduationcap").fixedSize() }
    }

    func drill() {
        Task { await store.drill(technique) }
    }

    func practicePuzzle() {
        Task { await store.practice(technique) }
    }
}
