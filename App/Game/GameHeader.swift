import SwiftUI
import SudokuCore

/// The game's title and status (difficulty, what a drill asks for, mistakes, timer, the Guide
/// button), in the navigation bar rather than over the board, so the board gets that room. Bar
/// items keep their size at large text sizes, so none of this ever pushes the board smaller.
struct GameHeader: ToolbarContent {
    let game: Game
    /// The panel bar's items, when they sit here instead (`panelBarInToolbar`).
    var barItems: [PanelItem] = []
    var context: EntryInterpreter.Context? = nil

    var body: some ToolbarContent {
        ToolbarItem(placement: .principal) { GameTitle(game: game) }
        #if os(iOS)
        if let context, !barItems.isEmpty {
            // Leading, beside the back button.
            ToolbarItemGroup(placement: .topBarLeading) {
                ForEach(barItems, id: \.self) { PanelItemView(game: game, item: $0, look: .toolbar, context: context) }
                    .disabled(game.deal != nil)
            }
        }
        #endif
        if game.guided && game.guideCardMove != nil {
            ToolbarItem(placement: .primaryAction) { GuideToggle(game: game) }
        }
        if GameStatus.shows(game) {
            ToolbarItem(placement: .primaryAction) { GameStatus(game: game) }
        }
    }
}

/// The title: a drill's prompt, a campaign level's name, or the game's title with its level under it.
struct GameTitle: View {
    let game: Game

    var body: some View {
        Group {
            if let drill = game.drill {
                // Not a Label: the bar would draw it as its icon only.
                HStack(spacing: 6) {
                    // Room for both symbols, so the swap when the move is found never moves the title.
                    ZStack {
                        Image(systemName: "scope").hidden()
                        Image(systemName: "checkmark.circle.fill").hidden()
                        Image(systemName: game.drillState == .searching ? "scope" : "checkmark.circle.fill")
                    }
                    Text(drillPrompt(drill))
                }
                .foregroundStyle(game.drillState == .searching ? Color.primary : Color.green)
            } else if let c = game.campaign, let ch = c.chapterInfo {
                HStack(spacing: 6) {
                    Image(systemName: c.step == .boss ? "crown.fill" : "map")
                    Text(ch.title(for: c.step))
                }
            } else if game.title != game.levelName {
                VStack(spacing: 0) {
                    Text(game.title)
                    Text(game.levelName).font(.caption).foregroundStyle(.secondary)
                }
            } else {
                Text(game.title)
            }
        }
        .font(.headline)
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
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

/// Guided mode is on: brings back the guide's card, or puts it away.
struct GuideToggle: View {
    @Environment(\.theme) private var theme
    let game: Game

    var body: some View {
        Button(game.guideCardHidden ? "Show guide" : "Hide guide", systemImage: "hand.point.up.left.fill") {
            withAnimation { game.guideCardHidden.toggle() }
        }
        .labelStyle(.iconOnly)
        .tint(game.guideCardHidden ? theme.accent : .secondary)
        .accessibilityIdentifier("guideButton")
    }
}

/// Mistakes, a campaign technique's uses, and the time: a race's running total, or the game's clock.
struct GameStatus: View {
    @Environment(\.theme) private var theme
    let game: Game
    @AppStorage("showTimer") private var showTimer = true
    @AppStorage("mistakeMode") private var mistakeMode: MistakeMode = .conflicts
    @Environment(CampaignProgress.self) private var progress

    /// Whether there's anything to show, so the bar has no empty item.
    static func shows(_ game: Game) -> Bool {
        let d = UserDefaults.standard
        let showTimer = d.object(forKey: "showTimer") as? Bool ?? true
        let solution = d.string(forKey: "mistakeMode") == MistakeMode.solution.rawValue
        let uses = game.campaign != nil && game.drill == nil && game.focusUses > 0
        let race = game.campaign?.step == .race && game.drillState == .searching
        return uses || solution || race || (showTimer && game.drill == nil)
    }

    var body: some View {
        HStack(spacing: 10) {
            if let c = game.campaign, game.drill == nil, game.focusUses > 0 {
                Text("\(focusName(c)) ×\(game.focusUses)")
                    .foregroundStyle(theme.accent)
                    .contentTransition(.numericText())
                    .accessibilityLabel("\(focusName(c)) used \(counted(game.focusUses, "time"))")
            }
            if mistakeMode == .solution {
                Label("\(game.mistakes)", systemImage: "xmark.circle")
                    .labelStyle(.titleAndIcon)
                    .foregroundStyle(game.mistakes > 0 ? .red : .secondary)
                    // The bar gives the row less than it needs, which cut the number off.
                    .fixedSize()
            }
            if let race = raceSoFar, game.drillState == .searching {
                // The race's time: the drills found so far, penalties included, plus this one.
                TimelineView(.periodic(from: .now, by: 1)) { ctx in
                    Text("\(race.found + 1)/\(CampaignProgress.raceLength) · \(formatTime(race.seconds + game.elapsed(at: ctx.date) + penalty))")
                        .monospacedDigit()
                }
            } else if showTimer && game.drill == nil {
                TimelineView(.periodic(from: .now, by: 1)) { ctx in
                    Text(formatTime(game.elapsed(at: ctx.date)))
                        .monospacedDigit()
                        .fixedSize()
                }
            }
        }
        .font(.subheadline)
        .foregroundStyle(.secondary)
        .lineLimit(1)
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
}
