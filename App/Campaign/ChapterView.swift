import SwiftUI
import SudokuCore

/// One chapter: its lesson, then its steps in order. Every step is open.
struct ChapterView: View {
    let chapter: CampaignChapter
    @Environment(GameStore.self) private var store

    var body: some View {
        List {
            Section {
                Text(chapter.lead.summary)
                    .font(.subheadline)
                NavigationLink(value: PlayRoute.lesson(chapter.id)) {
                    Label {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Lesson").font(.headline)
                            Text(chapter.family.count == 1 ? "How it works, with pictures" : "How each of them works, with pictures")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    } icon: {
                        Image(systemName: "book.fill").foregroundStyle(Color.accentColor)
                    }
                }
            }
            Section("Levels") {
                ForEach(chapter.steps, id: \.self) { step in
                    Button { Task { await store.playCampaign(chapter, step) } } label: {
                        CampaignStepRow(chapter: chapter, step: step)
                    }
                }
            }
        }
        .navigationTitle(chapter.title)
    }
}
