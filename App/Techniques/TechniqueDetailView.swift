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
                    Text("Only works when the puzzle has one answer.").font(.footnote).foregroundStyle(.secondary)
                }
            }
            if let chapter = CampaignChapter.teaching(technique) {
                Section {
                    NavigationLink {
                        LessonView(chapter: chapter, focus: technique, showsPlay: false)
                    } label: {
                        Label("Learn it step by step", systemImage: "book")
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
                Button("Drill: find the next move", systemImage: "scope", action: drill)
            }
            Button("Play a puzzle that needs it", systemImage: "graduationcap", action: practice)
        } header: {
            Text("Practice")
        } footer: {
            Text("A drill starts you right where the next move is \(technique.name). A full puzzle needs it somewhere.")
        }
    }

    func drill() {
        Task { await store.drill(technique) }
    }

    func practice() {
        Task { await store.practice(technique) }
    }
}
