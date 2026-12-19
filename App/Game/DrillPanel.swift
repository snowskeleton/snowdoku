import SwiftUI
import SudokuCore

/// Floats over the controls once the player makes the drill's move. In a campaign tutorial it
/// says how far along the tutorial is; in a race, the race's time.
struct DrillPanel: View {
    let game: Game
    /// The tallest the card may be (the controls' height): past it the explanation scrolls.
    let maxHeight: Double
    @Environment(GameStore.self) private var store
    @Environment(CampaignProgress.self) private var campaign

    var body: some View {
        if let drill = game.drill {
            VStack(alignment: .leading, spacing: 10) {
                Label("That's the \(drill.technique.name)!", systemImage: "checkmark.circle.fill")
                    .font(.headline)
                    .foregroundStyle(.green)
                if let note {
                    Text(note).font(.subheadline.bold())
                        .accessibilityIdentifier("drillNote")
                }
                if let step = game.drillFoundStep, game.campaign?.step != .race {
                    FitsOrScrolls {
                        Text(step.explanation)
                            .font(.subheadline)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                CardButtons {
                    if game.campaign?.step != .race {
                        Button("Keep solving", action: keepSolving)
                            .buttonStyle(.bordered)
                    }
                } trailing: {
                    Button(nextLabel, action: next)
                        .buttonStyle(.borderedProminent)
                }
            }
            .padding()
            .frame(maxWidth: .infinity, maxHeight: maxHeight > 0 ? maxHeight : nil, alignment: .topLeading)
            .fixedSize(horizontal: false, vertical: true)
            .background {
                RoundedRectangle(cornerRadius: 16)
                    .fill(.regularMaterial)
                    .strokeBorder(Color.primary.opacity(0.08))
            }
            .shadow(color: .black.opacity(0.18), radius: 12, y: 4)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("drillPanel")
            // A card has the controls' height at most; past this size it would show only a line or two.
            .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        }
    }

    /// The tutorial this puzzle belongs to.
    var tutorial: (chapter: CampaignChapter, index: Int)? {
        guard let c = game.campaign, case .tutorial(let i) = c.step, let ch = c.chapterInfo else { return nil }
        return (ch, i)
    }
    var tutorialDone: Bool { tutorial.map { campaign.isDone($0.chapter, .tutorial($0.index)) } ?? false }

    var raceFinished: Bool {
        if case .race(_, let finished, _, _) = game.campaignResult { return finished }
        return false
    }

    var nextLabel: String {
        if tutorial != nil { return tutorialDone ? "Continue" : "Next puzzle" }
        if game.campaign?.step == .race { return raceFinished ? "Race again" : "Next" }
        return "Next drill"
    }

    var note: String? {
        switch game.campaignResult {
        case .tutorial(let counted):
            guard let (ch, i) = tutorial else { return nil }
            let total = CampaignChapter.tutorialSolves
            if !counted { return "Hint used. Find one more." }
            return tutorialDone ? "Tutorial done!" : "\(min(campaign.tutorialSolves(ch, i), total)) of \(total)."
        case .race(let r, let finished, let best, let penalty):
            let extra = penalty > 0 ? " (+\(Int(penalty)) s)" : ""
            if !finished { return "\(r.found) of \(CampaignProgress.raceLength) · \(formatTime(r.seconds))\(extra)" }
            let ch = game.campaign?.chapterInfo
            let bestText = best ? "New best!" : ch.flatMap(campaign.bestRace).map { "Best \(formatTime($0))." } ?? ""
            return "Race done: \(formatTime(r.seconds))\(extra). \(bestText)"
        case nil:
            return nil
        }
    }

    func keepSolving() {
        withAnimation { game.drillState = .dismissed }
        store.save()
    }

    func next() {
        if let (ch, i) = tutorial {
            if tutorialDone, let next = store.nextCampaignStep(after: game) {
                Task { await store.playCampaign(next.chapter, next.step, fresh: true) }
            } else {
                Task { await store.playCampaign(ch, .tutorial(i), fresh: true) }
            }
            return
        }
        if let c = game.campaign, c.step == .race, let ch = c.chapterInfo {
            // "Race again" starts a new race; "Next" carries on with this one.
            if raceFinished { campaign.startRace(ch) }
            Task { await store.playCampaign(ch, .race, fresh: true) }
            return
        }
        guard let t = game.drill?.technique else { return }
        Task { await store.drill(t) }
    }
}
