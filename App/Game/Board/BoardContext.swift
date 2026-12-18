import SwiftUI
import SudokuCore

/// Everything a cell needs to draw itself, computed once per board render.
struct BoardContext {
    var selected: Int?
    /// Two or more selected cells (see `Game.multiSelection`).
    var multiSelection = CellSet()
    /// Digit to emphasize: the armed digit, else the selected cell's value.
    var highlightDigit: Int
    var peers: CellSet
    var conflicts: Set<Int>
    /// Per cell, the notes drawn red as mistakes: their digit is already placed among the cell's
    /// peers (`BoardRules.clashingNotes`). All zero when notes' mistakes aren't shown.
    var clashingNotes: [DigitMask]
    var mistakeMode: MistakeMode
    /// Tint the cells holding `highlightDigit`.
    var highlightSame: Bool
    /// Tint the empty cells with `highlightDigit` among their notes, and draw that note bold.
    var highlightNotes: Bool
    var highlightPeers: Bool
    // Hint overlay
    var hintHouses: CellSet = CellSet()
    var hintRoles: [Int: [Int: Highlight.Role]] = [:]   // cell -> digit (0 = cell) -> role
    var hintElims: Set<Candidate> = []
    var hintPlacements: Set<Candidate> = []
    var hintWrong: Set<Int> = []
    var hintMissing: Set<Candidate> = []
    /// Candidates a hint's pattern counts on that the board no longer has (`Highlight.Role.ghost`).
    var hintGhosts: Set<Candidate> = []
    /// A chain's links, drawn as arrows (a guided tutorial's move; `Game.guide`).
    var links: [ChainLink] = []
    /// Guided mode's reasons, drawn as lines crossing cells off (`GuideRays`).
    var rays: [GuideRay] = []
    /// The notes those rays start from, drawn in their ray's color.
    var rayNotes: [Candidate: Color] = [:]
    /// Guided mode's technique shape (`GuideShapeView`).
    var shape: GuideShape?
    /// The hint overlay shows a guided tutorial's move (`Game.guide`) or guided mode's next move
    /// (`Game.guidedMove`), not a hint: the player is meant to work with it, so the selection, the
    /// armed digit and the player's colors still show.
    var fromGuide = false
    /// A spotlight question's cells (nil when no spotlight limits the board).
    var spotlight: CellSet?
    /// The digit a bounced move clashes with, and the house they share.
    var clash: Int?
    var clashHouse = CellSet()
    /// A hint is drawing on the board. Its colors then stand alone: the selection, peer and
    /// same-digit tints are suppressed so the two kinds of highlighting don't mix.
    var hintOnBoard: Bool {
        !fromGuide && (!hintHouses.isEmpty || !hintRoles.isEmpty || !hintWrong.isEmpty || !hintMissing.isEmpty || !hintGhosts.isEmpty)
    }

    func isSelected(_ c: Int) -> Bool { multiSelection.isEmpty ? selected == c : multiSelection.contains(c) }

    @MainActor
    init(game: Game, mistakeMode: MistakeMode, showNoteMistakes: Bool = false, highlightSame: Bool, highlightNotes: Bool = true, highlightPeers: Bool) {
        selected = game.selected
        multiSelection = game.multiSelection
        // With several cells selected, no one cell's digit or peers stands out.
        let single = multiSelection.isEmpty ? game.selected : nil
        highlightDigit = game.armed?.digit ?? single.map { game.value($0) } ?? game.lastDigit ?? 0
        peers = single.map { Geometry.peerSets[$0] } ?? CellSet()
        // A digit held a move (`Game.unrevealed`) isn't shown as a conflict yet. Notes still go red
        // for it: any digit, right or wrong, makes its peers' copies stale, so that gives nothing away.
        conflicts = mistakeMode == .off ? [] : game.shownConflicts
        let values = game.values, notes = game.notes
        clashingNotes = mistakeMode == .off || !showNoteMistakes
            ? Array(repeating: 0, count: 81)
            : (0..<81).map { BoardRules.clashingNotes(at: $0, values: values, notes: notes) }
        self.mistakeMode = mistakeMode
        self.highlightSame = highlightSame
        self.highlightNotes = highlightNotes
        self.highlightPeers = highlightPeers
        if game.spotlightActive, let sp = game.spotlight, sp.cells.count < 81 { spotlight = sp.cells }
        if let c = game.coach, game.hint == nil {
            clash = c.clash
            if let h = c.clashHouse { clashHouse = Geometry.houseSets[h] }
        }

        if game.hint == nil, let m = game.guidedMove {
            // Guided mode: the reasons (rays, or a technique's highlights) and the move's cells (the digit to place in green,
            // the notes to add in green, the ones to take out struck through in red). No house tint: a player learns to spot
            // a box with one cell left, and a lit-up box hides that.
            fromGuide = true
            for hl in m.highlights where hl.role != .ghost { hintRoles[hl.cell, default: [:]][hl.digit] = hl.role }
            hintGhosts = Set(m.highlights.filter { $0.role == .ghost }.map { Candidate($0.cell, $0.digit) })
            let cands = m.cells.map { Candidate($0, m.digit) }
            switch m.kind {
            case .place: hintPlacements = Set(cands)
            case .addNotes: hintMissing = Set(cands)
            case .removeNotes: hintElims = Set(cands)
            case .clear: hintWrong = Set(m.cells)
            }
            links = m.links
            rays = m.rays
            rayNotes = GuideRays.sourceNotes(m.rays, digit: m.digit, values: values)
            if let sh = m.shape {
                shape = sh
                rayNotes = GuideShapeView.notes(sh)
            }
            return
        }
        if game.hint == nil, let g = game.guide, game.drillState == .searching {
            // The move as a hint would draw it at its answer, but without its placements (the
            // player makes them): the pattern, the candidates it removes, and its chain's links.
            fromGuide = true
            for hl in g.highlights where hl.role != .ghost { hintRoles[hl.cell, default: [:]][hl.digit] = hl.role }
            hintGhosts = Set(g.highlights.filter { $0.role == .ghost }.map { Candidate($0.cell, $0.digit) })
            // Only the candidates still to remove: one the player took out is done.
            hintElims = Set(g.eliminations.filter { game.notes[$0.cell] & Mask.bit($0.digit) != 0 })
            links = g.links
            return
        }
        guard let h = game.hint else { return }
        switch h.hint {
        case .solved: break
        case .wrongValues(let cells):
            hintWrong = Set(cells)
        case .missingCandidates(let cs):
            hintMissing = Set(cs)
        case .unfinishedNotes(let u):
            if h.level >= .region { hintHouses = Geometry.houseSets[u.box] }
            if h.level == .pattern { hintRoles[u.cell] = [0: .pattern] }
            if h.level >= .answer { hintMissing = Set(u.additions) }
        case .clashingNotes(let c):
            if h.level >= .region { hintHouses = Geometry.houseSets[c.house] }
            if h.level >= .pattern {
                hintRoles[c.placed] = [0: .pattern]
                hintElims = h.level >= .answer ? Set(c.notes) : [c.note]
            }
        case .step(let s, _):
            if h.level >= .region {
                let hs = s.houses.isEmpty ? Geometry.sharedHouses(s.patternCells.array) : s.houses
                for house in hs { hintHouses |= Geometry.houseSets[house] }
                if hs.isEmpty { hintHouses = s.patternCells }
                hintGhosts = Set(s.highlights.filter { $0.role == .ghost }.map { Candidate($0.cell, $0.digit) })
            }
            if h.level >= .pattern {
                for hl in s.highlights where hl.role != .ghost { hintRoles[hl.cell, default: [:]][hl.digit] = hl.role }
            }
            if h.level >= .answer {
                hintElims = Set(s.eliminations)
                hintPlacements = Set(s.placements)
            }
        }
        if hintOnBoard {
            self.highlightSame = false
            self.highlightNotes = false
            self.highlightPeers = false
        }
    }
}
