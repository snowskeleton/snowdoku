import SwiftUI

/// The Fill key, in whichever look the layout gives it. A tap toggles Fill (`Game.fillNotes`);
/// a long press offers to fill every note or clear them all, with Cancel. (A `.simultaneousGesture`:
/// `onLongPressGesture` on a Button never fires, as the button's own gesture wins.)
struct FillControl<Key: View>: View {
    let game: Game
    /// Draws the key; it calls the action it's given on a tap.
    @ViewBuilder let key: (_ tap: @escaping () -> Void) -> Key
    @State private var showingOptions = false
    /// Set by a long press, so the tap the same touch ends with doesn't also toggle Fill.
    @State private var longPressed = false

    var body: some View {
        key(tap)
            .simultaneousGesture(LongPressGesture(minimumDuration: 0.5).onEnded { _ in
                longPressed = true
                showingOptions = true
            })
            .accessibilityAction(named: "Note options") { showingOptions = true }
            .confirmationDialog("Notes", isPresented: $showingOptions, titleVisibility: .hidden) {
                Button("Fill All Notes") { game.fillAllNotes() }
                Button("Clear All Notes", role: .destructive) { game.clearAllNotes() }
                #if os(iOS)
                // The dialog is a popover there, which hides a cancel-role button.
                Button("Cancel") {}
                #else
                Button("Cancel", role: .cancel) {}
                #endif
            }
            .onChange(of: showingOptions) { _, showing in if !showing { longPressed = false } }
    }

    private func tap() {
        if longPressed { longPressed = false; return }
        game.fillNotes()
    }
}
