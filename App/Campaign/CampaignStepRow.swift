import SwiftUI
import SudokuCore

/// A step of a chapter: what it is, whether it's done, and whether it's the one suggested next.
struct CampaignStepRow: View {
    @Environment(\.theme) private var theme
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
        var parts: [String] = []
        if case .tutorial(let i) = step, !done, progress.tutorialSolves(chapter, i) > 0 {
            parts.append("\(progress.tutorialSolves(chapter, i)) of \(CampaignChapter.tutorialSolves)")
        }
        if step == .race, let best = progress.bestRace(chapter) { parts.append("Best \(formatTime(best))") }
        if upNext { parts.append("Up next") }
        return (parts + [chapter.subtitle(for: step)]).filter { !$0.isEmpty }.joined(separator: " · ")
    }

    @ViewBuilder var icon: some View {
        if done {
            Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
        } else {
            switch step {
            case .boss: Image(systemName: "crown.fill").foregroundStyle(.orange)
            case .race: Image(systemName: "stopwatch").foregroundStyle(theme.accent)
            case .tutorial: Image(systemName: "graduationcap.fill").foregroundStyle(theme.accent)
            case .endless: Image(systemName: "infinity").foregroundStyle(theme.accent)
            default: Image(systemName: "play.circle.fill").foregroundStyle(theme.accent)
            }
        }
    }
}
