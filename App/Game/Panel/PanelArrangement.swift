/// Where the control panel's groups go: a few candidate shapes, widest first, each with the
/// narrowest width it fits. The view shows the first that fits (`ControlPanel`). Knows groups by
/// role and their item counts, never what a key does.
///
/// - Rows: each group a single row: the digits (with the notes pad's row under them), then the
///   switch and the actions.
/// - Grids: digits (and notes) folded into 3x3 grids, the switch and the actions in columns.
/// - Grids with the actions as icons in the bar, for when even the grids don't fit.
enum PanelArrangement {
    /// Space between keys of a block, and between blocks.
    static let keySpacing = 6.0
    static let blockSpacing = 12.0
    /// How far keys may shrink below their height when the board needs the room: the board
    /// takes its full size first, and the keys get what's left (`GameView`).
    static let minimumKeyScale = 0.7
    /// The narrowest a key may get in each shape before the next shape is tried.
    static let minRowKey = 34.0
    static let minGridKey = 40.0

    static func candidates(_ groups: [PanelGroup]) -> [PanelLayout] {
        let bar = groups.first { $0.role == .bar }?.items ?? []
        let actions = groups.first { $0.role == .actions }?.items ?? []
        var layouts = [rows(groups, bar: bar), grids(groups, bar: bar, actionsInBar: false)]
        if !actions.isEmpty { layouts.append(grids(groups, bar: bar, actionsInBar: true)) }
        return layouts
    }

    static func rows(_ groups: [PanelGroup], bar: [PanelItem]) -> PanelLayout {
        var blocks: [PanelBlock] = []
        for g in groups {
            switch g.role {
            case .digits:
                blocks.append(PanelBlock(role: .digits, rows: [PanelRow(items: g.items, size: .row)]))
            case .notes:
                // Under the digits, in the digits' block, so each note sits below its digit.
                if let i = blocks.firstIndex(where: { $0.role == .digits }) {
                    blocks[i].rows.append(PanelRow(items: g.items, size: .noteRow))
                } else {
                    blocks.append(PanelBlock(role: .notes, rows: [PanelRow(items: g.items, size: .noteRow)]))
                }
            case .modes, .actions:
                blocks.append(PanelBlock(role: g.role, rows: [PanelRow(items: g.items, size: .row)]))
            case .bar:
                break
            }
        }
        return PanelLayout(shape: .rows, bar: bar, blocks: blocks, minWidth: minWidth(blocks, key: minRowKey))
    }

    static func grids(_ groups: [PanelGroup], bar: [PanelItem], actionsInBar: Bool) -> PanelLayout {
        var blocks: [PanelBlock] = [], barActions: [PanelItem] = []
        for g in groups {
            switch g.role {
            case .digits, .notes:
                let rows = stride(from: 0, to: g.items.count, by: 3).map { PanelRow(items: Array(g.items[$0..<min($0 + 3, g.items.count)]), size: .grid) }
                blocks.append(PanelBlock(role: g.role, rows: rows))
            case .actions where actionsInBar:
                barActions = g.items
            case .modes, .actions:
                // A column as tall as the grids; a short one keeps its last slots empty.
                let height = max(3, g.items.count)
                let rows = (0..<height).map { PanelRow(items: [$0 < g.items.count ? g.items[$0] : nil], size: .grid) }
                blocks.append(PanelBlock(role: g.role, rows: rows))
            case .bar:
                break
            }
        }
        return PanelLayout(shape: actionsInBar ? .gridsActionsInBar : .grids, barActions: barActions, bar: bar,
                           blocks: blocks, minWidth: minWidth(blocks, key: minGridKey))
    }

    /// The width at which every key gets at least `key` points.
    static func minWidth(_ blocks: [PanelBlock], key: Double) -> Double {
        let keys = blocks.map { b in Double(b.columns) * key + Double(max(b.columns - 1, 0)) * keySpacing }
        return keys.reduce(0, +) + Double(max(blocks.count - 1, 0)) * blockSpacing
    }
}
