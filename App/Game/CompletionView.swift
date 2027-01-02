import SwiftUI
import SudokuCore

struct CompletionView: View {
    let game: Game
    @Environment(GameStore.self) private var store
    @Environment(CampaignProgress.self) private var campaign
    /// The card's width, whatever it says: wider for large text, up to the screen's. Sized to its contents
    /// instead, it came out narrow and off center when the next button's title changed as it appeared.
    @ScaledMetric private var scaledWidth = 300.0

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: headlineIcon).font(.system(size: 48)).foregroundStyle(headlineColor)
            Text(headline).font(.largeTitle.bold()).multilineTextAlignment(.center)
            Text("\(subtitle) · \(formatTime(game.elapsed()))")
                .foregroundStyle(.secondary)
            if game.hintsUsed > 0 || game.mistakes > 0 {
                Text("\(counted(game.hintsUsed, "hint")) · \(counted(game.mistakes, "mistake"))")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            if let note = campaignNote {
                Text(note).font(.callout).multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            } else if !advancedTechniques.isEmpty {
                Text("Techniques: \(advancedTechniques.map(\.name).formatted())")
                    .font(.footnote).multilineTextAlignment(.center).foregroundStyle(.secondary)
            }
            if !game.isTutorial { RatingStars(game: game) }
            if game.isRepeat { Text("Already counted").font(.footnote).foregroundStyle(.secondary) }
            // Side by side, or stacked when large text doesn't leave the room.
            ViewThatFits(in: .horizontal) {
                HStack { buttons }.fixedSize()
                VStack { buttons }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(28)
        .frame(maxWidth: max(300, scaledWidth))
        .glassCard(cornerRadius: 32)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("completionCard")
        .padding()
    }

    @ViewBuilder var buttons: some View {
        Button(game.campaign == nil ? "Home" : "Back", action: store.leaveGame).glassButton()
        Button(nextTitle) { Task { await AdBreak.movingOn(from: game); nextPuzzle() } }.glassProminentButton()
    }

    var chapter: CampaignChapter? { game.campaign?.chapterInfo }
    var step: CampaignStep? { game.campaign?.step }
    /// The step still has to be done, and this solve didn't count toward it: a boss solved with hints or the
    /// guide, or a tutorial's last puzzle whose move took a hint.
    var needsRetry: Bool { store.needsRetry(game) }
    var finishedChapter: Bool { step == .boss && game.hintsUsed == 0 && !game.wasGuided }

    var headline: String {
        if finishedChapter { return "Chapter complete!" }
        return "Solved!"
    }
    var headlineIcon: String { finishedChapter ? "crown.fill" : needsRetry ? "checkmark.circle" : "checkmark.seal.fill" }
    var headlineColor: Color { finishedChapter ? .orange : needsRetry ? .secondary : .green }

    var subtitle: String {
        if let ch = chapter, let step { return ch.title(for: step) }
        return game.levelName
    }

    var campaignNote: String? {
        guard let c = game.campaign, let ch = chapter else { return nil }
        if needsRetry { return game.hintsUsed > 0 ? "No hints to move on." : "No guide to move on." }
        let next = finishedChapter ? store.nextCampaignStep(after: game)?.chapter : nil
        return Self.usedNote(c.focus.count == 1 ? c.focus.first!.name : ch.title, uses: game.focusUses, opens: next?.id == ch.id ? nil : next?.title)
    }

    /// "You used Full House 21 times. Hidden Single in a Box is open."
    static func usedNote(_ name: String, uses: Int, opens next: String?) -> String? {
        let parts = [uses > 0 ? "You used \(name) \(counted(uses, "time"))." : nil, next.map { "\($0) is open." }]
        let text = parts.compactMap { $0 }.joined(separator: " ")
        return text.isEmpty ? nil : text
    }

    var nextTitle: String {
        if game.drill != nil && game.campaign == nil { return "Next drill" }
        guard let ch = chapter, let step else { return store.unfinished(after: game) == nil ? "Next puzzle" : "Continue" }
        if needsRetry { return "Try another" }
        if step == .endless { return "Next puzzle" }
        if finishedChapter { return "Next chapter" }
        // A tutorial takes several puzzles.
        if game.isTutorial && !campaign.isDone(ch, step) { return "Next puzzle" }
        return "Next level"
    }

    /// Techniques worth calling out (every puzzle uses singles).
    var advancedTechniques: [Technique] {
        game.techniques.filter { !$0.isSingle }
    }

    func nextPuzzle() {
        if game.campaign != nil {
            guard let next = store.nextCampaignStep(after: game) else { store.leaveGame(); return }
            Task { await store.playCampaign(next.chapter, next.step, fresh: game.drill != nil) }
            return
        }
        if let t = game.drill?.technique {
            Task { await store.drill(t) }
            return
        }
        Task { await store.nextPuzzle(after: game) }
    }
}
