/// One way to lay the panel out (`PanelArrangement`).
struct PanelLayout: Hashable {
    enum Shape: Hashable { case rows, grids, gridsActionsInBar }

    var shape: Shape
    /// Actions moved into the bar, before its own items.
    var barActions: [PanelItem] = []
    /// The bar's own items: the highlighter and the game menu, at its trailing end.
    var bar: [PanelItem]
    /// Blocks of keys, side by side, top-aligned.
    var blocks: [PanelBlock]
    /// The narrowest width this layout fits.
    var minWidth: Double

    /// Every item, in reading order: the bar, then the keys block by block, row by row.
    var items: [PanelItem] {
        barActions + bar + blocks.flatMap { $0.rows.flatMap { $0.items.compactMap { $0 } } }
    }
}
