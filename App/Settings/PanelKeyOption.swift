/// A control the player can hide from the control panel (Settings → Entry → Keys). Undo, the
/// digits and the game menu always show.
enum PanelKeyOption: String, CaseIterable, Identifiable {
    case redo, hint, highlight

    var id: String { rawValue }
    /// The `@AppStorage` key. Every option defaults to shown.
    var key: String { "panelShows." + rawValue }

    var item: PanelItem {
        switch self {
        case .redo: .redo
        case .hint: .hint
        case .highlight: .highlight
        }
    }

    var title: String {
        switch self {
        case .redo: "Redo"
        case .hint: "Hint"
        case .highlight: "Highlighter"
        }
    }

    var detail: String {
        switch self {
        case .redo: "Puts back what Undo took away."
        case .hint: "Shows the next step to take."
        case .highlight: "Paints cells in colors, to mark them for yourself."
        }
    }
}
