import SudokuCore

/// What the guide's card tells the player to do (`Game.guidedMove`): the tap, hold or drag, in
/// the player's own entry setup, and a short title for the stage.
enum GuideInstruction {
    static func text(_ m: GuideMove, gestures: [[Int]], hold: Bool) -> String {
        let d = m.digit
        let cell = Geometry.cellName(m.cells.first ?? 0)
        switch m.kind {
        case .place:
            return hold ? "Hold \(cell) to place \(d)." : "Tap \(cell) to place \(d)."
        case .clear:
            return "Tap \(cell) to take the \(d) out."
        case .addNotes, .removeNotes:
            let adding = m.kind == .addNotes
            let action = adding ? "note \(d)" : "take \(d) out"
            if gestures.count == 1, let g = gestures.first {
                return g.count == 1
                    ? "Tap \(Geometry.cellName(g[0])) to \(action)."
                    : "Drag across \(list(g.map(Geometry.cellName))) to \(action)."
            }
            let spots = adding ? "green spots" : "red notes"
            return gestures.contains { $0.count > 1 }
                ? "Drag across the \(spots) to \(action). Start where the finger shows."
                : "Tap each of the \(spots) to \(action)."
        }
    }

    /// "7s · Pair", or the technique's name.
    static func title(_ m: GuideMove) -> String {
        if let t = m.technique { return t.name }
        let stage = switch m.stage {
        case .fix: "Fix"
        case .single: "Single"
        case .pair: "Pair"
        case .fullNotes: "Full notes"
        case .technique: "Technique"
        }
        return "\(m.digit)s · \(stage)"
    }

    static func list(_ items: [String]) -> String {
        items.count < 3 ? items.joined(separator: " and ") : items.dropLast().joined(separator: ", ") + ", and " + items.last!
    }
}
