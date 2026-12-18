/// Items that belong together in the control panel, such as the nine digits. The arrangement
/// places whole groups, folding each by its role, so it never has to guess from the items.
struct PanelGroup: Hashable, Identifiable {
    enum Role: Hashable {
        /// Big digits: a row of nine, or a 3x3 grid.
        case digits
        /// The notes pad's digits, folded like the big ones.
        case notes
        /// The Digits / Notes / Center switch: a row, or a column beside the grid.
        case modes
        /// Undo, Redo, Hint: a row, a column, or icons in the bar when space is short.
        case actions
        /// The slim row above the keys: the highlighter and the game menu.
        case bar
    }

    var role: Role
    var items: [PanelItem]

    var id: Role { role }
}
