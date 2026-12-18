/// One control in the control panel under the board. What it is, not where it goes or how it's
/// drawn: `PanelContents` lists them, `PanelArrangement` places them, `PanelItemView` draws them.
enum PanelItem: Hashable {
    /// A big digit: the one set of digits, or the digits pad of two.
    case digit(Int)
    /// A digit of the two-pad layout's notes pad.
    case note(Int)
    /// A key of the Digits / Notes / Center switch.
    case mode(PadMode)
    case undo, redo, hint
    /// The highlighter.
    case highlight
    /// The game menu (•••).
    case menu
}
