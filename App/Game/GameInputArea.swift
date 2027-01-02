import SwiftUI

/// The control panel, with the hint panel, guide card, drill result and Finish pill floating over it so nothing moves
/// when they appear. The hint panel and the guide card are anchored to the bottom of the screen and grow upward (the
/// guide card no higher than the panel, so the board stays clear). So does a spotlight's or tutorial's coach card.
struct GameInputArea: View {
    @Bindable var game: Game
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.panelBarInToolbar) private var barInToolbar
    /// The control panel's height: the most the guide card may cover.
    @State private var height = 0.0
    @State private var tip: Tip?
    @AppStorage("smartEntry") private var smartEntry = true

    var body: some View {
        ControlPanel(game: game)
        // Under a hint every control is locked, and a tap anywhere on them closes the hint, so a
        // stray tap meant for the hint's close button never undoes a move.
        .disabled(game.hint != nil)
        .overlay {
            if game.hint != nil {
                Color.clear
                    .contentShape(.rect)
                    .onTapGesture { withAnimation { game.hint = nil } }
                    // Gone the moment the hint is: a fading catcher would eat the next tap.
                    .allowsHitTesting(game.hint != nil)
                    .transition(.identity)
                    .accessibilityHidden(true)
            }
        }
        .overlay(alignment: .bottom) {
            if game.hint != nil {
                HintPanel(game: game, maxHeight: height)
                    .fixedSize(horizontal: false, vertical: true)
                    .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
            }
        }
        .onGeometryChange(for: Double.self) { $0.size.height } action: { height = $0 }
        .overlay(alignment: .bottom) {
            // A spotlight's or tutorial's coach card, over the keys like a hint, so the board stays
            // clear; its close button gives the keys back.
            if game.hint == nil && game.coach != nil && game.coaching {
                CoachPanel(game: game, maxHeight: height)
                    .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
            }
        }
        .overlay(alignment: .bottom) {
            // Guided mode: the move and why, over the pads (the guide arms the digits).
            if game.hint == nil && game.guideCardMove != nil && !game.guideCardHidden {
                GuidePanel(game: game, maxHeight: height)
                    .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
            }
        }
        .overlay(alignment: .bottom) {
            if game.drillState == .found && game.drill != nil && game.hint == nil && !game.isComplete {
                DrillPanel(game: game, maxHeight: height)
                    .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
            }
        }
        .overlay(alignment: .top) {
            if game.canAutoComplete && game.hint == nil {
                Button("Finish", systemImage: "wand.and.stars", action: finish)
                    .font(.headline)
                    .glassProminentButton()
                    .buttonBorderShape(.capsule)
                    .controlSize(.large)
                    // Float over the bar, never over the board; with no bar, over the top keys.
                    .offset(y: barInToolbar ? 0 : -54)
                    .transition(reduceMotion ? .opacity : .scale.combined(with: .opacity))
            }
        }
        .overlay(alignment: .top) {
            // Where the Finish pill goes, which takes its place.
            if let tip, game.hint == nil, !game.canAutoComplete, !game.isComplete {
                TipCard(text: tip.text(smart: smartEntry)) { self.tip = nil }
                    .transition(reduceMotion ? .opacity : .scale.combined(with: .opacity))
            }
        }
        .onChange(of: game.revision) {
            if tip == .stuck { tip = nil }
            if let t = Tip.due(for: game), t.take() { tip = t }
        }
        // Restarts with every move.
        .task(id: game.revision) {
            guard Tip.stuck.isDue() else { return }
            try? await Task.sleep(for: Tip.stuckAfter)
            if !Task.isCancelled, Tip.allowed(in: game), !game.isPaused, Tip.stuck.take() { tip = .stuck }
        }
        .task(id: tip) {
            guard tip != nil else { return }
            try? await Task.sleep(for: .seconds(10))
            if !Task.isCancelled { tip = nil }
        }
        // Not `disabled`: the keys would go gray for a moment at every start and fill.
        .allowsHitTesting(game.deal == nil)
        .animation(.spring(duration: 0.3), value: tip)
        .animation(.spring(duration: 0.3), value: game.canAutoComplete)
        .animation(.spring(duration: 0.3), value: game.drillState)
        .animation(.spring(duration: 0.3), value: game.coach)
        .animation(.spring(duration: 0.3), value: game.guided)
        .animation(.spring(duration: 0.3), value: game.guideCardHidden)
    }

    func finish() {
        Task { await game.autoComplete(animated: !reduceMotion) }
    }
}
