import SwiftUI
import SudokuCore

struct GameView: View {
    @Bindable var game: Game
    @Environment(GameStore.self) private var store
    @Environment(StatsStore.self) private var stats
    @AppStorage("autoComplete") private var autoCompletePref = true
    @AppStorage("autoCompleteThreshold") private var autoCompleteThreshold = 15
    @AppStorage("padLayout") private var padLayout: PadLayout = .standard
    @AppStorage("noteNotation") private var notation: NoteNotation = .standard
    @AppStorage("smartEntry") private var smartEntry = true
    #if os(iOS)
    @AppStorage(Ads.showsKey) private var wantsAds = false
    #endif
    @FocusState private var focused: Bool
    /// Landscape-ish space: board on the left, controls and pads on the right.
    @State private var isWide = false
    @AppStorage(PanelKeyOption.highlight.key) private var showsHighlight = true
    /// How far the system's own column beside the content reaches in (the iPhone Duo's cover screen
    /// puts the navigation bar's back button and the status bar there).
    @State private var sideInset = 0.0

    var body: some View {
        Group {
            if isWide {
                HStack(spacing: 24) {
                    BoardView(game: game)
                        .anchorPreference(key: BoardBoundsKey.self, value: .bounds) { $0 }
                    VStack(spacing: 16) {
                        Spacer(minLength: 0)
                        GameInputArea(game: game)
                        // Here rather than across the bottom, so the board gets the full height.
                        #if os(iOS)
                        if showsAds { AdBanner() }
                        #endif
                    }
                    .frame(maxWidth: 360)
                }
                .padding()
            } else {
                // The board comes first: it takes the full width, or as much as fits above the
                // controls at their smallest, and the controls shrink to fit under it (keys down
                // to `ControlPanel.minimumKeyScale`). So nothing, text size included, shrinks the board.
                VStack(spacing: 12) {
                    Spacer(minLength: 0)
                    BoardView(game: game)
                        .anchorPreference(key: BoardBoundsKey.self, value: .bounds) { $0 }
                        .layoutPriority(2)
                    Spacer(minLength: 0)
                    GameInputArea(game: game)
                        .layoutPriority(1)
                }
                .padding([.horizontal, .bottom])
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .environment(\.panelBarInToolbar, barInToolbar)
        .backgroundPreferenceValue(BoardBoundsKey.self) { GameBackground(board: $0) }
        .background {
            Color.clear
                .ignoresSafeArea()
                .onGeometryChange(for: Double.self) { max($0.safeAreaInsets.leading, $0.safeAreaInsets.trailing) } action: { sideInset = $0 }
        }
        #if os(iOS)
        // The banner ad, under everything (beside the board it sits under the keys instead).
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if showsAds && !isWide { AdBanner() }
        }
        #endif
        .onGeometryChange(for: Bool.self) { $0.size.width > $0.size.height * 1.15 } action: { isWide = $0 }
        .navigationTitle(game.title)
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .toolbar { GameHeader(game: game, barItems: barInToolbar ? barItems : [], context: entryContext) }
        .focusable()
        .focused($focused)
        .focusEffectDisabled()
        .onAppear { focused = true }
        .onKeyPress(phases: .down, action: handleKey)
        .onChange(of: game.isComplete) { _, done in
            if done { store.recordCompletion(game) }
            if done && game.drill == nil { Task { await stats.recordMoves(game) } }
        }
        // A drill's move is the drill; whatever the player solves after it isn't tracked.
        .onChange(of: game.drillState) { _, s in
            if s == .found {
                store.recordCampaignDrill(game)
                Metrics.drillFound(game)
                // Tutorials point at the answer until the last one, so their times say little about skill.
                if !game.isTutorial || game.campaign?.stage == .alone {
                    if let t = game.drill?.technique { stats.recordDrill(t) }
                    Task { await stats.recordMoves(game) }
                }
            }
        }
        .onChange(of: game.digitFirst) { _, d in
            if let d, game.drill == nil, game.campaign == nil, !game.wasGuided { stats.recordDigitFirst(d) }
        }
        // Every edit (notes too) changes the undo history; digits placed by other means change values.
        .onChange(of: game.values) { store.save() }
        .onChange(of: game.revision) { store.save() }
        .onChange(of: game.highlights) { store.save() }
        .onChange(of: autoCompletePref) { game.refreshAutoComplete() }
        .onChange(of: autoCompleteThreshold) { game.refreshAutoComplete() }
        .sensoryFeedback(.success, trigger: game.isComplete)
        .sensoryFeedback(.error, trigger: game.mistakes)
        .sensoryFeedback(.warning, trigger: game.attempts)
        .sensoryFeedback(.warning, trigger: game.refusals)
        .sensoryFeedback(.impact(weight: .light), trigger: game.digitsCompleted)
        .sensoryFeedback(.selection, trigger: game.entryModeSwitches)
        .overlay {
            if game.isComplete { CompletionView(game: game) }
        }
    }

    /// Tutorials have no ads; nor do Snowdoku Plus and gift links, unless the player turned them back on; nor the Mac.
    var showsAds: Bool {
        #if os(iOS)
        Ads.isEnabled && Ads.areOn(unlocked: Ads.isUnlocked, wanted: wantsAds) && !game.isTutorial
        #else
        false
        #endif
    }

    /// Stacked, with a side column: the panel bar's items move up beside the back button.
    var barInToolbar: Bool { !isWide && sideInset > 20 }

    var entryContext: EntryInterpreter.Context {
        .init(style: EntryStyle(smartEntry: smartEntry, layout: padLayout), padMode: game.padMode, notation: notation)
    }

    var barItems: [PanelItem] {
        let groups = PanelContents.groups(.init(style: entryContext.style, notation: notation, hidden: showsHighlight ? [] : [.highlight]))
        return groups.first { $0.role == .bar }?.items ?? []
    }

    func showHint() {
        withAnimation { game.requestHint() }
    }

    /// Arrow = one cell, Option+arrow = same spot in the next box, Command+arrow = board edge.
    func moveKind(_ press: KeyPress) -> Game.MoveKind {
        if press.modifiers.contains(.command) { return .edge }
        if press.modifiers.contains(.option) { return .box }
        return .cell
    }

    /// What a number key enters (`EntryInterpreter`), from this view's settings.
    func keyMode(shift: Bool) -> EntryMode {
        EntryInterpreter.mode(for: .keyboard(shift: shift),
                              in: .init(style: EntryStyle(smartEntry: smartEntry, layout: padLayout), padMode: game.padMode, notation: notation))
    }

    /// Shifted number-row symbols (US layout) map to small digits.
    static let shiftedDigits: [Character: Int] = ["!": 1, "@": 2, "#": 3, "$": 4, "%": 5, "^": 6, "&": 7, "*": 8, "(": 9]

    /// Number = big digit, Shift+number = small (note) digit. With one pad in Notes or Center mode, a
    /// plain number is that kind of note, and N steps through the modes. With the Smart Entry pad, a
    /// plain number is a note too, as its keys are.
    func handleKey(_ press: KeyPress) -> KeyPress.Result {
        if let ch = press.characters.first {
            if let d = ch.wholeNumberValue, (1...9).contains(d) {
                game.tapDigit(d, mode: keyMode(shift: press.modifiers.contains(.shift))); return .handled
            }
            if let d = Self.shiftedDigits[ch] {
                game.tapDigit(d, mode: keyMode(shift: true)); return .handled
            }
        }
        switch press.key {
        case .upArrow: game.moveSelection(dr: -1, dc: 0, kind: moveKind(press))
        case .downArrow: game.moveSelection(dr: 1, dc: 0, kind: moveKind(press))
        case .leftArrow: game.moveSelection(dr: 0, dc: -1, kind: moveKind(press))
        case .rightArrow: game.moveSelection(dr: 0, dc: 1, kind: moveKind(press))
        case .delete, .deleteForward: game.erase()
        case .escape:
            if game.hint != nil { withAnimation { game.hint = nil } }
            else if game.highlighting != nil { game.highlighting = nil }
            else { game.clearSelection() }
        default:
            switch press.characters.lowercased() {
            case "h": showHint()
            case "n" where EntryStyle(smartEntry: smartEntry, layout: padLayout) == .modeSwitch: game.choosePadMode(game.padMode.next(notation))
            case "z" where press.modifiers.contains(.command): press.modifiers.contains(.shift) ? game.redo() : game.undo()
            case "u": game.undo()
            default: return .ignored
            }
        }
        return .handled
    }
}
