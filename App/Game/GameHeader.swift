import SwiftUI
import SudokuCore

/// Difficulty, mistake count and timer above the board; in a drill, what to look for.
struct GameHeader: View {
    let game: Game
    @AppStorage("showTimer") private var showTimer = true
    @AppStorage("mistakeMode") private var mistakeMode: MistakeMode = .conflicts
    @Environment(CampaignProgress.self) private var progress

    var body: some View {
        HStack {
            if let c = game.campaign, game.drill == nil, let ch = c.chapterInfo {
                Label(ch.title(for: c.step), systemImage: c.step == .boss ? "crown.fill" : "map")
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer()
                if game.focusUses > 0 {
                    Text("\(focusName(c)) ×\(game.focusUses)")
                        .foregroundStyle(Color.accentColor)
                        .contentTransition(.numericText())
                        .accessibilityLabel("\(focusName(c)) used \(counted(game.focusUses, "time"))")
                }
            } else if let drill = game.drill {
                Label {
                    Text(drillPrompt(drill))
                } icon: {
                    // Room for both symbols, so the swap when the move is found never moves the board.
                    ZStack {
                        Image(systemName: "scope").hidden()
                        Image(systemName: "checkmark.circle.fill").hidden()
                        Image(systemName: game.drillState == .searching ? "scope" : "checkmark.circle.fill")
                    }
                }
                    .foregroundStyle(game.drillState == .searching ? Color.primary : Color.green)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer()
            } else {
                Label(game.levelName, systemImage: "chart.bar.fill")
                    .foregroundStyle(.secondary)
                Spacer()
            }
            if game.guided && game.guidedMove != nil {
                // Guided mode is on: brings back the guide's card, or puts it away.
                Button(game.guideCardHidden ? "Show guide" : "Hide guide", systemImage: "hand.point.up.left.fill") {
                    withAnimation { game.guideCardHidden.toggle() }
                }
                .labelStyle(GuideButtonLabel())
                .buttonStyle(.bordered)
                .buttonBorderShape(.capsule)
                .controlSize(.small)
                .tint(game.guideCardHidden ? Color.accentColor : .secondary)
                .accessibilityLabel(game.guideCardHidden ? "Show guide" : "Hide guide")
                .accessibilityIdentifier("guideButton")
                // Drawn full size but laid out no taller than the text, so turning the guide on never moves the board.
                .padding(.vertical, -6)
            }
            if mistakeMode == .solution {
                Label("\(game.mistakes)", systemImage: "xmark.circle")
                    .foregroundStyle(game.mistakes > 0 ? .red : .secondary)
            }
            if let race = raceSoFar, game.drillState == .searching {
                // The race's time: the drills found so far, penalties included, plus this one.
                TimelineView(.periodic(from: .now, by: 1)) { ctx in
                    Text("\(race.found + 1)/\(CampaignProgress.raceLength) · \(formatTime(race.seconds + game.elapsed(at: ctx.date) + penalty))")
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
            } else if showTimer && game.drill == nil {
                TimelineView(.periodic(from: .now, by: 1)) { ctx in
                    Text(formatTime(game.elapsed(at: ctx.date)))
                        .monospacedDigit()
                }
                .foregroundStyle(.secondary)
            }
        }
        .font(.subheadline)
    }

    /// The icon and "Guide", whichever way the button goes (its accessibility label says which).
    struct GuideButtonLabel: LabelStyle {
        func makeBody(configuration: Configuration) -> some View {
            HStack(spacing: 4) {
                configuration.icon
                Text("Guide")
            }
        }
    }

    /// In a race, the race so far (before this drill).
    var raceSoFar: CampaignProgress.Race? {
        guard let c = game.campaign, c.step == .race, let ch = c.chapterInfo else { return nil }
        return progress.race(ch) ?? CampaignProgress.Race()
    }

    /// This drill's penalty so far.
    var penalty: Double {
        Double(game.hintsUsed) * CampaignProgress.hintPenalty + Double(game.mistakes) * CampaignProgress.mistakePenalty
    }

    /// The technique a campaign level is about (the chapter's name for a whole family).
    func focusName(_ c: CampaignContext) -> String {
        c.focus.count == 1 ? c.focus.first!.name : c.chapterInfo?.title ?? ""
    }

    func drillPrompt(_ d: Drill) -> String {
        guard game.drillState == .searching else { return "Found: \(d.technique.name)" }
        if let p = game.spotlight?.prompt { return p }
        switch game.campaign?.stage {
        case .guided: return "Follow the \(d.technique.name)"
        case .digit: return "Find the \(d.technique.name)"
        default: return "Find: \(d.technique.name)"
        }
    }
}
