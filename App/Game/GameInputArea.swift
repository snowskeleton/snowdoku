import SwiftUI

/// The control panel, with the hint panel, drill result and Finish pill floating over it so nothing moves when they
/// appear. The hint panel is anchored to the bottom of the screen and grows upward. A spotlight's coach card
/// sits just above the keys.
struct GameInputArea: View {
    @Bindable var game: Game
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ControlPanel(game: game) { coachPanel }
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
                HintPanel(game: game)
                    .fixedSize(horizontal: false, vertical: true)
                    .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
            }
        }
        .overlay(alignment: .bottom) {
            if game.drillState == .found && game.drill != nil && game.hint == nil && !game.isComplete {
                DrillPanel(game: game)
                    .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
            }
        }
        .overlay(alignment: .top) {
            if game.canAutoComplete && game.hint == nil {
                Button("Finish puzzle", systemImage: "wand.and.stars", action: finish)
                    .font(.headline)
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
                    .controlSize(.large)
                    .shadow(color: .black.opacity(0.2), radius: 8, y: 3)
                    // Float just above the bar, never over the buttons.
                    .offset(y: -54)
                    .transition(reduceMotion ? .opacity : .scale.combined(with: .opacity))
            }
        }
        .animation(.spring(duration: 0.3), value: game.canAutoComplete)
        .animation(.spring(duration: 0.3), value: game.drillState)
        .animation(.spring(duration: 0.3), value: game.coach)
    }

    /// Taller than its anchor, so it overflows upward from the anchor's bottom edge.
    @ViewBuilder var coachPanel: some View {
        if game.hint == nil && game.coach != nil && game.coaching {
            CoachPanel(game: game)
                .fixedSize(horizontal: false, vertical: true)
                .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
        }
    }

    func finish() {
        Task { await game.autoComplete(animated: !reduceMotion) }
    }
}
