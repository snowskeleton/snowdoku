import SwiftUI
import SudokuCore

/// The controls under the board (beside it when wide): a slim bar, then the keys. Lists what it
/// holds (`PanelContents`), shows the first of `PanelArrangement`'s shapes that fits, and draws each
/// item (`PanelItemView`). `keysTop` floats over the keys' top edge and grows upward (the coach card).
struct ControlPanel<KeysTop: View>: View {
    @Bindable var game: Game
    @ViewBuilder var keysTop: () -> KeysTop
    @AppStorage("padLayout") private var layout: PadLayout = .standard
    @AppStorage("smartEntry") private var smartEntry = true
    @AppStorage("noteNotation") private var notation: NoteNotation = .standard
    @AppStorage(PanelKeyOption.redo.key) private var showsRedo = true
    @AppStorage(PanelKeyOption.hint.key) private var showsHint = true
    @AppStorage(PanelKeyOption.highlight.key) private var showsHighlight = true
    /// Key heights stay the same at every text size (only what's drawn on them grows), so a large
    /// text size never takes room from the board.
    private let rowKeyHeight = 56.0
    private let noteRowKeyHeight = 44.0
    private let gridKeyHeight = 48.0

    var body: some View {
        let context = EntryInterpreter.Context(style: game.entryStyle(smartEntry: smartEntry, layout: layout),
                                               padMode: game.padMode, notation: notation)
        let groups = PanelContents.groups(.init(style: context.style, notation: notation, hidden: hidden))
        ViewThatFits(in: .horizontal) {
            ForEach(PanelArrangement.candidates(groups), id: \.self) { panel($0, context) }
        }
    }

    var hidden: Set<PanelItem> {
        var h: Set<PanelItem> = []
        if !showsRedo { h.insert(.redo) }
        if !showsHint { h.insert(.hint) }
        if !showsHighlight { h.insert(.highlight) }
        return h
    }

    func panel(_ arranged: PanelLayout, _ context: EntryInterpreter.Context) -> some View {
        VStack(spacing: 12) {
            bar(arranged, context)
            keys(arranged, context)
                .overlay(alignment: .top) {
                    // A zero-height anchor on the keys' top edge; the card's bottom sits just above it.
                    Color.clear.frame(height: 0)
                        .overlay(alignment: .bottom) { keysTop().padding(.bottom, 8) }
                }
        }
        .frame(minWidth: arranged.minWidth)
    }

    func bar(_ arranged: PanelLayout, _ context: EntryInterpreter.Context) -> some View {
        HStack(spacing: 4) {
            ForEach(arranged.barActions, id: \.self) { PanelItemView(game: game, item: $0, look: .bar, context: context) }
            Spacer()
            ForEach(arranged.bar, id: \.self) { PanelItemView(game: game, item: $0, look: .bar, context: context) }
        }
        .font(.title3)
        // The bar's buttons are a fixed size; past this their icons would outgrow them.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .disabled(game.isComplete)
    }

    /// Every block in one grid, so keys keep one width across blocks; an empty, zero-width column
    /// between blocks makes their gap (`PanelArrangement.blockSpacing`, two key spacings).
    func keys(_ arranged: PanelLayout, _ context: EntryInterpreter.Context) -> some View {
        let rowCount = arranged.blocks.map(\.rows.count).max() ?? 0
        return Grid(horizontalSpacing: PanelArrangement.keySpacing, verticalSpacing: PanelArrangement.keySpacing) {
            ForEach(0..<rowCount, id: \.self) { r in
                GridRow {
                    ForEach(Array(arranged.blocks.enumerated()), id: \.offset) { b, block in
                        if b > 0 { Color.clear.frame(width: 0, height: 0) }
                        let row = r < block.rows.count ? block.rows[r] : nil
                        ForEach(0..<block.columns, id: \.self) { c in
                            if let row, c < row.items.count, let item = row.items[c] {
                                PanelItemView(game: game, item: item, look: .key(height: height(row.size)), context: context)
                            } else {
                                let h = row.map { height($0.size) } ?? 0
                                Color.clear.frame(minHeight: h * PanelArrangement.minimumKeyScale, maxHeight: h)
                            }
                        }
                    }
                }
            }
        }
        .disabled(game.isComplete)
        // While highlighting, the palette covers the keys.
        .overlay {
            if game.highlighting != nil { HighlightPalette(game: game) }
        }
    }

    func height(_ size: PanelRow.Size) -> Double {
        switch size {
        case .row: rowKeyHeight
        case .noteRow: noteRowKeyHeight
        case .grid: gridKeyHeight
        }
    }
}
