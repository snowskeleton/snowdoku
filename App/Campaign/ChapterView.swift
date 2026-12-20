import SwiftUI
import SudokuCore

/// One chapter: its lesson, then its steps in order. Every step is open.
struct ChapterView: View {
    @Environment(\.theme) private var theme
    let chapter: CampaignChapter
    @Environment(GameStore.self) private var store

    var body: some View {
        GlassPage(spacing: 24) {
            GlassSection {
                Text(chapter.lead.summary)
                    .font(.subheadline)
                    .glassRow()
                NavigationLink(value: PlayRoute.lesson(chapter.id)) {
                    Label {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Lesson").font(.headline)
                            Text("How it works")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    } icon: {
                        Image(systemName: "book.fill").foregroundStyle(theme.accent)
                    }
                }
                .buttonStyle(GlassRowStyle(chevron: true))
            }
            GlassSection(title: "Levels") {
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
