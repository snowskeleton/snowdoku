/// Keys laid out as rows of equal-width keys.
struct PanelBlock: Hashable {
    var role: PanelGroup.Role
    var rows: [PanelRow]
    var columns: Int { rows.map(\.items.count).max() ?? 0 }
}
