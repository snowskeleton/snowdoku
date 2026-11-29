import SwiftUI
import SudokuCore

/// A step of a chapter: what it is, whether it's done, and whether it's the one suggested next.
struct CampaignStepRow: View {
    let chapter: CampaignChapter
    let step: CampaignStep
    @Environment(CampaignProgress.self) private var progress

    var body: some View {
        HStack(spacing: 12) {
            icon
                .font(.title3)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(chapter.title(for: step)).font(.headline).foregroundStyle(.primary)
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityValue(done ? "Done" : upNext ? "Up next" : "")
    }

    var done: Bool { progress.isDone(chapter, step) }
    var upNext: Bool { !done && progress.upNext(chapter) == step }

    var detail: String {
        if case .lesson(let i) = step, !done, progress.lessonAnswers(chapter, i) > 0 {
            return "\(progress.lessonAnswers(chapter, i)) of \(CampaignChapter.lessonLevels[i].count) · \(chapter.subtitle(for: step))"
        }
        if step == .drills && !done { return "\(progress.cleanDrills(chapter)) of \(CampaignProgress.drillsNeeded) · \(chapter.subtitle(for: step))" }
        return upNext ? "Up next · \(chapter.subtitle(for: step))" : chapter.subtitle(for: step)
    }

    @ViewBuilder var icon: some View {
        if done {
            Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
        } else {
            switch step {
            case .boss: Image(systemName: "crown.fill").foregroundStyle(.orange)
            case .drills: Image(systemName: "stopwatch").foregroundStyle(Color.accentColor)
            case .lesson: Image(systemName: "graduationcap.fill").foregroundStyle(Color.accentColor)
            case .endless: Image(systemName: "infinity").foregroundStyle(Color.accentColor)
            default: Image(systemName: "play.circle.fill").foregroundStyle(Color.accentColor)
            }
        }
    }
}
