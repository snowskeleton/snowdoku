import SwiftUI
import SudokuCore

/// The digit pads. Two pads: big digits (values) and small digits (notes). One pad: a single set of
/// digits plus a Digits / Notes / Center switch (Digits / Notes with Auto notes). With Smart Entry on,
/// either layout is just its big digits, which enter notes (`Game.usesSmartPad`). With a cell selected they
/// enter into it; with none selected, tapping arms a digit to apply to many cells.
/// Wide spaces get single rows; narrower ones get 3x3 grids side by side.
struct DigitPads: View {
    @Bindable var game: Game
    @AppStorage("padLayout") private var layout: PadLayout = .standard
    @AppStorage("noteNotation") private var notation: NoteNotation = .standard
    @AppStorage("smartEntry") private var smartEntry = true
    @ScaledMetric private var rowKeyHeight = 56.0
    @ScaledMetric private var noteRowKeyHeight = 44.0
    @ScaledMetric private var gridKeyHeight = 48.0

    var body: some View {
        Group {
            switch layout {
            case .twoPads: twoPads
            case .onePad: onePad
            }
        }
        .disabled(game.isComplete)
        // While highlighting, the palette covers the pads.
        .overlay {
            if game.highlighting != nil { HighlightPalette(game: game) }
        }
        // Past this size the pads would squeeze the board too much.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    var smart: Bool { game.usesSmartPad(smartEntry) }

    /// What a key from `source` enters, from these views' settings (so they redraw when one changes).
    func mode(_ source: KeySource) -> EntryMode {
        EntryInterpreter.mode(for: source, in: .init(layout: layout, padMode: game.padMode, smartPad: smart, notation: notation))
    }

    /// The smart pad keeps just the big digits, in one row at every width.
    @ViewBuilder var twoPads: some View {
        if smart {
            row(small: false)
        } else {
            twoPadRowsAndGrids
        }
    }

    var twoPadRowsAndGrids: some View {
        ViewThatFits(in: .horizontal) {
            VStack(spacing: 8) {
                row(small: false)
                row(small: true)
            }
            .frame(minWidth: 600)
            HStack(spacing: 14) {
                grid(small: false)
                grid(small: true)
            }
        }
    }

    /// One set of digits, then a column of mode keys and a column of actions (Undo, Redo, Hint; the
    /// controls row is hidden in this layout), all the same size. When wide, the same keys in one row.
    /// Keys keep one height in every mode so nothing jumps, and skip the remaining counts.
    /// The smart pad has no mode keys: its big digits enter notes.
    var onePad: some View {
        let smart = smart, modes = PadMode.shown(notation)
        let mode = mode(.mainPad)
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: 6) {
                ForEach(1...9, id: \.self) { d in
                    DigitKey(game: game, digit: d, mode: mode, height: rowKeyHeight, showsRemaining: false, drawnBig: smart)
                }
                if !smart {
                    Color.clear.frame(width: 6, height: 1)
                    ForEach(modes, id: \.self) { modeKey($0, height: rowKeyHeight) }
                }
                Color.clear.frame(width: 6, height: 1)
                ForEach(0..<3, id: \.self) { actionKey($0, height: rowKeyHeight) }
            }
            .frame(minWidth: 600)
            Grid(horizontalSpacing: 6, verticalSpacing: 6) {
                ForEach(0..<3, id: \.self) { r in
                    GridRow {
                        ForEach(1...3, id: \.self) { k in
                            DigitKey(game: game, digit: r * 3 + k, mode: mode, height: gridKeyHeight, showsRemaining: false, drawnBig: smart)
                        }
                        if !smart {
                            // Auto notes have two modes: the column's last slot stays empty.
                            if r < modes.count { modeKey(modes[r], height: gridKeyHeight) } else { Color.clear.frame(height: gridKeyHeight) }
                        }
                        actionKey(r, height: gridKeyHeight)
                    }
                }
            }
        }
    }

    /// A key of the Digits / Notes / Center switch.
    func modeKey(_ m: PadMode, height: Double) -> some View {
        ModeKey(title: m.title(notation), mode: m, on: game.padMode.shown(notation) == m, height: height) { game.choosePadMode(m) }
    }

    /// Undo, Redo or Hint (no Erase in this layout: tapping a cell's digit again clears it). The
    /// highlighter and the game menu sit in the row above the pad (`GameInputArea`).
    @ViewBuilder func actionKey(_ i: Int, height: Double) -> some View {
        switch i {
        case 0:
            ActionKey(title: "Undo", systemImage: "arrow.uturn.backward", height: height, action: game.undo)
                .disabled(!game.canUndo)
        case 1:
            ActionKey(title: "Redo", systemImage: "arrow.uturn.forward", height: height, action: game.redo)
                .disabled(!game.canRedo)
        default:
            ActionKey(title: "Hint", systemImage: "lightbulb", height: height) { withAnimation { game.requestHint() } }
                .disabled(game.guided)
        }
    }

    /// The two-pad layout's rows and grids; its notes pad uses the Manual / Auto notation. With the
    /// smart pad, the big digits enter notes in that notation.
    func row(small: Bool) -> some View {
        HStack(spacing: 6) {
            ForEach(1...9, id: \.self) { d in
                DigitKey(game: game, digit: d, mode: mode(small ? .notesPad : .mainPad), height: small ? noteRowKeyHeight : rowKeyHeight, drawnBig: smart)
            }
        }
    }

    func grid(small: Bool) -> some View {
        Grid(horizontalSpacing: 6, verticalSpacing: 6) {
            ForEach(0..<3, id: \.self) { r in
                GridRow {
                    ForEach(1...3, id: \.self) { k in
                        DigitKey(game: game, digit: r * 3 + k, mode: mode(small ? .notesPad : .mainPad), height: gridKeyHeight, drawnBig: smart)
                    }
                }
            }
        }
    }
}
