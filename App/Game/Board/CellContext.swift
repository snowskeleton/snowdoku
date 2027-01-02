import SwiftUI
import SudokuCore

/// What one cell draws: its share of the `BoardContext`. A cell whose share hasn't changed isn't drawn
/// again when the rest of the board changes, so a tap costs the few cells it touches. Everything
/// `CellView` shows comes from here, and nothing that says more than this one cell shows: a highlighted
/// digit the cell doesn't have isn't mentioned, or every cell would be drawn again with it.
struct CellContext: Equatable {
    /// What the cell is filled with.
    enum Fill: Equatable {
        case none
        case hintWrong, hintPlacement, hintCell, hintHouse
        case clash, clashHouse, conflict
        case selected, peer, sameDigit, noteDigit
        case player(HighlightColor)
        case inSpotlight, outsideSpotlight
    }

    var value = 0
    var isGiven = false
    var fill = Fill.none
    var isSelected = false
    /// Shown in red: a conflicting or wrong entry, or a cell a hint flagged as wrong.
    var isMarkedWrong = false
    /// A digit outside the spotlight: context the player reads but can't change.
    var isDimmed = false
    /// The cell's digit is still on its way (`DealView` draws it).
    var isDealt = false
    /// The glass the highlighted digit puts on the cell, if any.
    var glass: GlassHighlights.Kind?
    /// `Game.flashes`.
    var flashes = 0
    /// The player's own color and the spotlight, for VoiceOver.
    var highlight: HighlightColor?
    var isInSpotlight = false
    /// An empty cell's notes.
    var notes = NotesContext()
}

/// What an empty cell's notes draw (`NotesView`), apart from the rest of the cell so that a tint coming
/// or going leaves them alone.
struct NotesContext: Equatable {
    var notes: DigitMask = 0
    /// Drawn side by side in the middle (`Game.drawsCentered`), not each in its spot.
    var isCentered = false
    var roles: [Int: Highlight.Role] = [:]
    /// Notes a hint takes out, adds, or counts on though the cell has lost them.
    var eliminated: DigitMask = 0
    var missing: DigitMask = 0
    var ghosts: DigitMask = 0
    /// The guide's rays' colors, for the notes they start from.
    var rays: [Int: [Color]] = [:]
    /// Notes drawn red as mistakes (`BoardContext.clashingNotes`).
    var clashing: DigitMask = 0
    /// Notes still on their way (`DealView` draws them).
    var dealt: DigitMask = 0
    /// The highlighted digit, drawn bold, if it's one of the cell's.
    var bold: DigitMask = 0

    /// Every digit drawn: the notes, and what a hint or the guide names, noted or not.
    var shown: DigitMask {
        roles.keys.reduce(rays.keys.reduce(notes | eliminated | missing | ghosts) { $0 | Mask.bit($1) }) { $0 | Mask.bit($1) }
    }
}

extension BoardContext {
    /// Every cell's share.
    @MainActor
    func cells(_ game: Game) -> [CellContext] {
        func masks(_ cs: Set<Candidate>) -> [DigitMask] {
            var m = [DigitMask](repeating: 0, count: 81)
            for c in cs { m[c.cell] |= Mask.bit(c.digit) }
            return m
        }
        let eliminated = masks(hintElims), missing = masks(hintMissing), ghosts = masks(hintGhosts)
        let placements = Set(hintPlacements.map(\.cell))
        var rays: [Int: [Int: [Color]]] = [:]
        for (n, colors) in rayNotes { rays[n.cell, default: [:]][n.digit] = colors }
        let values = game.values, notes = game.notes, flashes = game.flashes, highlights = game.highlights
        let digit = Mask.bit(max(highlightDigit, 1))

        return (0..<81).map { c in
            var x = CellContext()
            x.value = Int(values[c])
            x.isGiven = game.isGiven(c)
            x.isSelected = isSelected(c)
            x.flashes = flashes[c]
            x.highlight = HighlightColor(rawValue: highlights[c])
            x.isInSpotlight = spotlight?.contains(c) ?? false
            x.isDimmed = spotlight != nil && !x.isInSpotlight && x.value != 0 && x.value != highlightDigit
            x.isMarkedWrong = isMarkedWrong(c, game)
            x.isDealt = x.value != 0 && dealing[c] != 0
            // The highlighted digit here, unless it's still being dealt.
            var match: GlassHighlights.Kind?
            if highlightDigit != 0, dealing[c] & digit == 0 {
                if x.value == highlightDigit { match = highlightSame ? .value : nil }
                else if x.value == 0, highlightNotes, notes[c] & digit != 0 { match = .note }
            }
            x.glass = glass && !hintOnBoard ? match : nil
            x.fill = fill(c, x, match: glass ? nil : match, placements: placements)
            guard x.value == 0 else { return x }
            var n = NotesContext(notes: notes[c], isCentered: game.drawsCentered(c, notation))
            if let roles = hintRoles[c] { n.roles = roles.filter { $0.key != 0 } }
            n.eliminated = eliminated[c]
            n.missing = missing[c]
            n.ghosts = ghosts[c] & ~notes[c]
            n.rays = rays[c] ?? [:]
            n.clashing = clashingNotes[c]
            n.dealt = dealing[c]
            if highlightNotes, highlightDigit != 0 { n.bold = digit & n.shown }
            x.notes = n
            return x
        }
    }

    private func fill(_ c: Int, _ x: CellContext, match: GlassHighlights.Kind?, placements: Set<Int>) -> CellContext.Fill {
        if hintWrong.contains(c) { return .hintWrong }
        if placements.contains(c) { return .hintPlacement }
        if hintRoles[c]?[0] != nil { return .hintCell }
        if clash == c { return .clash }
        if x.isSelected && !hintOnBoard { return .selected }
        if conflicts.contains(c) { return .conflict }
        // The player's colors give way only to a hint's, so the two never mix.
        if !hintOnBoard, let h = x.highlight { return .player(h) }
        if let match { return match == .value ? .sameDigit : .noteDigit }
        if hintHouses.contains(c) { return .hintHouse }
        if clashHouse.contains(c) { return .clashHouse }
        if spotlight != nil { return x.isInSpotlight ? .inSpotlight : .outsideSpotlight }
        if highlightPeers && peers.contains(c) { return .peer }
        return .none
    }

    @MainActor
    private func isMarkedWrong(_ c: Int, _ game: Game) -> Bool {
        if hintWrong.contains(c) { return true }
        guard game.value(c) != 0, !game.isGiven(c) else { return false }
        return switch mistakeMode {
        case .solution: game.isWrong(c) && !game.isUnrevealed(c)
        case .conflicts: conflicts.contains(c)
        case .off: false
        }
    }
}
