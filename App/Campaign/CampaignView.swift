import SwiftUI
import SudokuCore

/// The campaign path: parts, each a list of chapters, labeled with the tier they prepare for.
/// Every chapter is open, so a player can start anywhere.
struct CampaignView: View {
    var body: some View {
        GlassPage(spacing: 24) {
            ForEach(Array(CampaignChapter.parts.enumerated()), id: \.offset) { i, part in
                GlassSection(title: "\(part) · \(CampaignChapter.tier(ofPart: i + 1).name)") {
                    ForEach(CampaignChapter.all.filter { $0.part == i + 1 }) { ch in
                        NavigationLink(value: PlayRoute.chapter(ch.id)) {
                            CampaignChapterRow(chapter: ch)
                        }
                        .buttonStyle(GlassRowStyle(chevron: true))
                    }
                }
            }
        }
        .navigationTitle("Lessons")
    }
}
