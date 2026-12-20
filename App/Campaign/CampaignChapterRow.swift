import SwiftUI
import SudokuCore

/// A chapter in the campaign list: number, title, the levels it teaches and how far along it is.
struct CampaignChapterRow: View {
    @Environment(\.theme) private var theme
    let chapter: CampaignChapter
    @Environment(CampaignProgress.self) private var progress

    var body: some View {
        HStack(spacing: 12) {
            status
                .font(.title3)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(chapter.index + 1). \(chapter.title)").font(.headline)
                Text(levels).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if !progress.isComplete(chapter) && progress.fraction(chapter) > 0 {
                Gauge(value: progress.fraction(chapter)) {}
                    .gaugeStyle(.accessoryCircularCapacity)
                    .scaleEffect(0.5)
                    .frame(width: 28, height: 28)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue(accessibilityStatus)
    }

    /// "Medium 3", or "Medium 3–4" for a family spanning levels (the part's header names the tier).
    var levels: String {
        let all = Set(chapter.family.map(\.level)).sorted()
        guard let first = all.first, let last = all.last else { return "" }
        guard last != first, last.tier == first.tier, let n = last.number else { return first.name }
        return "\(first.name)–\(n)"
    }

    @ViewBuilder var status: some View {
        if progress.isComplete(chapter) {
            Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
        } else {
            Image(systemName: "circle.dashed").foregroundStyle(progress.hasProgress(chapter) ? theme.accent : Color.secondary)
        }
    }

    var accessibilityStatus: String {
        progress.isComplete(chapter) ? "Done" : progress.hasProgress(chapter) ? "In progress" : "Not started"
    }
}
