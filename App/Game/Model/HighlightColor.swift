/// A color the player paints cells with (the highlighter in the controls), to mark cells for
/// themselves: a chain's two colors, cells to come back to. Saved with the game, outside the
/// journal: highlights never change the board, so undo leaves them alone.
enum HighlightColor: UInt8, CaseIterable, Codable, Identifiable {
    case yellow = 1, green, blue, purple, pink, orange

    var id: UInt8 { rawValue }
    var name: String { "\(self)".capitalized }
}

/// What a tap on the board does while highlighting: paint a color, or take highlights off.
enum HighlightBrush: Equatable {
    case color(HighlightColor)
    case eraser

    /// The value a cell gets under this brush (0 = no highlight).
    var value: UInt8 {
        switch self {
        case .color(let c): c.rawValue
        case .eraser: 0
        }
    }
}
