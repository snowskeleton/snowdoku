import SwiftUI
import SudokuCore

struct TechniqueDetailView: View {
    let technique: Technique
    /// Off when opened from a hint mid-game, where starting another game would be a surprise.
    var showsPractice = true
    @Environment(GameStore.self) private var store

    var body: some View {
        List {
            Section {
                Text(technique.summary).font(.headline)
                LabeledContent("Difficulty", value: technique.difficulty.name)
                LabeledContent("Category", value: technique.category.name)
                if technique.assumesUniqueness {
                    Text("Assumes one solution.").font(.footnote).foregroundStyle(.secondary)
                }
            }
            if let chapter = CampaignChapter.teaching(technique) {
                Section {
                    NavigationLink {
                        LessonView(chapter: chapter, focus: technique, showsPlay: false)
                    } label: {
                        Label("Lesson", systemImage: "book")
                    }
                } footer: {
                    Text("A lesson with pictures.")
                }
            } else {
                Section("How it works") {
                    ForEach(Array(technique.guide.enumerated()), id: \.offset) { _, paragraph in
                        Text(LocalizedStringKey(paragraph))
                    }
                }
            }
            if let drill = DrillBank.example(for: technique) {
                Section("Example") {
                    TechniqueExample(drill: drill)
                }
            }
            if showsPractice { practiceSection }
        }
        .navigationTitle(technique.name)
        .onAppear { Metrics.techniqueOpened(technique) }
    }

    var practiceSection: some View {
        Section {
            if DrillBank.hasDrills(for: technique) {
                Button("Drill", systemImage: "scope", action: drill)
            }
            Button("Puzzle", systemImage: "graduationcap", action: practice)
        } header: {
            Text("Practice")
        }
    }

    func drill() {
        Task { await store.drill(technique) }
    }

    func practice() {
        Task { await store.practice(technique) }
    }
}
