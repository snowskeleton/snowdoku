import SwiftUI
import SudokuCore

/// The campaign path: parts, each a list of chapters, labeled with the tier they prepare for. A chapter opens when the one before it
/// is finished (by beating its boss).
struct CampaignView: View {
    @Environment(CampaignProgress.self) private var progress

    var body: some View {
        List {
            ForEach(Array(CampaignChapter.parts.enumerated()), id: \.offset) { i, part in
                Section("\(part) · \(CampaignChapter.tier(ofPart: i + 1).name)") {
                    ForEach(CampaignChapter.all.filter { $0.part == i + 1 }) { ch in
                        NavigationLink(value: PlayRoute.chapter(ch.id)) {
                            CampaignChapterRow(chapter: ch)
                        }
                        .disabled(!progress.isUnlocked(ch))
                    }
                }
            }
        }
        .navigationTitle("Campaign")
    }
}
