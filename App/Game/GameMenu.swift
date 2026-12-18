import SwiftUI
import SudokuCore

/// The game menu (•••) above the pads: Guide Me, notes, Shuffle, highlights, Restart and Settings.
struct GameMenu<MenuLabel: View>: View {
    @Bindable var game: Game
    @ViewBuilder let label: () -> MenuLabel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var confirmingRestart = false
    @State private var confirmingGuide = false
    #if os(iOS)
    @State private var showingSettings = false
    #else
    @Environment(\.openSettings) private var openSettings
    #endif

    var body: some View {
        Menu {
            if game.canGuide {
                // Turning it on asks first: a guided game stays out of the statistics.
                Toggle(isOn: Binding(get: { game.guided },
                                     set: { on in if on && !game.wasGuided { confirmingGuide = true } else { setGuided(on) } })) {
                    Label("Guide Me", systemImage: "hand.point.up.left")
                }
            }
            Section {
                Button(game.canUnfill ? "Unfill Notes" : "Fill Notes", systemImage: game.fillSymbol, action: game.fillNotes)
                Button(action: game.fillAllNotes) {
                    Label("Fill All Notes", systemImage: "rectangle.grid.3x3")
                }
                Button("Clear All Notes", systemImage: "square.slash", role: .destructive, action: game.clearAllNotes)
                    .disabled(!game.notes.contains { $0 != 0 })
            }
            Section {
                if game.canShuffle {
                    Menu("Shuffle", systemImage: "shuffle") {
                        shuffle("Flip", "arrow.up.and.down.righttriangle.up.righttriangle.down", .flip)
                        shuffle("Mirror", "arrow.left.and.right.righttriangle.left.righttriangle.right", .mirror)
                        shuffle("Rotate", "rotate.right", .rotate)
                        Button("Change Digits", systemImage: "textformat.123") {
                            var rng = SystemRandomNumberGenerator()
                            apply(.relabel(using: &rng))
                        }
                        Button("Random", systemImage: "dice") {
                            var rng = SystemRandomNumberGenerator()
                            apply(.random(using: &rng))
                        }
                    }
                }
                if game.hasHighlights {
                    Button("Clear Highlights", systemImage: "highlighter", action: game.clearHighlights)
                }
                Button("Restart", systemImage: "arrow.counterclockwise") { confirmingRestart = true }
                    .disabled(!game.canUndo)
            }
            Button("Settings", systemImage: "gear", action: showSettings)
        } label: {
            label()
        }
        .menuIndicator(.hidden)
        .accessibilityLabel("Game menu")
        .disabled(game.isComplete)
        .confirmationDialog("Guide you through this puzzle?", isPresented: $confirmingGuide, titleVisibility: .visible) {
            Button("Guide Me") { setGuided(true) }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The guide shows each move and you make it, one digit at a time. A guided game doesn't count toward your statistics.")
        }
        .confirmationDialog("Restart this puzzle?", isPresented: $confirmingRestart, titleVisibility: .visible) {
            Button("Restart", role: .destructive) { withAnimation { game.restart() } }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Clears every digit and note you entered. The clock keeps running.")
        }
        #if os(iOS)
        .sheet(isPresented: $showingSettings, onDismiss: game.resumeClock) {
            NavigationStack {
                SettingsView()
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done") { showingSettings = false }
                        }
                    }
            }
            .onAppear(perform: game.pauseClock)
        }
        #endif
    }

    func setGuided(_ on: Bool) {
        withAnimation { game.setGuided(on) }
    }

    func shuffle(_ title: String, _ symbol: String, _ t: GridTransform) -> some View {
        Button(title, systemImage: symbol) { apply(t) }
    }

    func apply(_ t: GridTransform) {
        if reduceMotion { game.shuffle(t) } else { withAnimation(.easeInOut(duration: 0.35)) { game.shuffle(t) } }
    }

    func showSettings() {
        #if os(iOS)
        showingSettings = true
        #else
        openSettings()
        #endif
    }
}
