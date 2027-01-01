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
    /// The Note style setting, which Auto notes are drawn by (`Game.drawsCentered`).
    var notation: NoteNotation
    /// Tint the cells holding `highlightDigit`.
    var highlightSame: Bool
    /// Tint the empty cells with `highlightDigit` among their notes, and draw that note bold.
    var highlightNotes: Bool
    var highlightPeers: Bool
    /// Draw the highlighted digit's cells under glass (`GlassHighlights`) instead of tinting them:
    /// Settings → Appearance → Glass, on iOS / macOS 26.
    var glass: Bool
    /// The numbers still arriving (`Game.deal`), per cell: `DealView` draws them, and no highlight shows them early.
    var dealing = [DigitMask](repeating: 0, count: 81)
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
    /// The notes those rays start from, drawn in their ray's color (in both, for a note two start from).
    var rayNotes: [Candidate: [Color]] = [:]
    /// The cells the move is about: a ray ends at them instead of crossing them off.
    var rayTargets: Set<Int> = []
    /// Guided mode's technique shape (`GuideShapeView`), also drawn for hints and tutorials.
    var shape: GuideShape?
    /// Changes when the rays or shape should draw out afresh (a new move, a hint's next level).
    var drawingKey = ""
    /// The hint overlay shows a guided tutorial's move (`Game.guide`) or guided mode's next move
    /// (`Game.guidedMove`), not a hint: the player is meant to work with it, so the selection, the
    /// armed digit and the player's colors still show.
    var fromGuide = false
    /// A spotlight question's cells, or the lit part of the introduction's board (nil when nothing limits the board).
    var spotlight: CellSet?
    /// The digit a bounced move clashes with, and the house they share.
    var clash: Int?
    var clashHouse = CellSet()
    /// A hint is drawing on the board. Its colors then stand alone: the selection, peer and
    /// same-digit tints are suppressed so the two kinds of highlighting don't mix.
    var hintOnBoard: Bool {
        !fromGuide && (!hintHouses.isEmpty || !hintRoles.isEmpty || !hintWrong.isEmpty || !hintMissing.isEmpty || !hintGhosts.isEmpty
                       || !rays.isEmpty || shape != nil)
    }

    /// Draws a move: what its reasoning uses, and with the `answer`, `items` themselves (the digits
    /// to place and the notes to add in green, the notes to take out struck through in red).
    /// Without, the cells to look at.
    private mutating func show(_ m: GuideMove, _ items: [Candidate], answer: Bool = true) {
        for hl in m.highlights where hl.role != .ghost { hintRoles[hl.cell, default: [:]][hl.digit] = hl.role }
        hintGhosts = Set(m.highlights.filter { $0.role == .ghost }.map { Candidate($0.cell, $0.digit) })
        if answer {
            switch m.kind {
            case .place: hintPlacements = Set(items)
            case .addNotes: hintMissing = Set(items)
            case .removeNotes: hintElims = Set(items)
            case .clear: hintWrong = Set(items.map(\.cell))
            }
            links = m.links
        } else if hintRoles.isEmpty && m.shape == nil {
            for x in m.items { hintRoles[x.cell] = [0: .pattern] }
        }
        rays = m.rays
        rayTargets = Set(items.map(\.cell)).union(m.highlights.map(\.cell))
        rayNotes = GuideRays.sourceNotes(rays)
        if let s = m.shape {
            shape = answer ? s : s.withoutArrows
            rayNotes = GuideShapeView.notes(s)
        }
    }

    /// Draws as much of a hint's move as its level gives away: where to look, then the pattern (or
    /// the cells), then the move.
    private mutating func reveal(_ m: GuideMove, _ level: HintLevel) {
        guard level >= .region else { return }
        let look = m.houses.isEmpty ? Geometry.sharedHouses(m.lookAt) : m.houses
        for h in look { hintHouses |= Geometry.houseSets[h] }
        if look.isEmpty { hintHouses = CellSet(m.lookAt) }
        guard level >= .pattern else {
            hintGhosts = Set(m.highlights.filter { $0.role == .ghost }.map { Candidate($0.cell, $0.digit) })
            return
        }
        show(m, m.items, answer: level == .answer)
        drawingKey = "hint\(level.rawValue)" + m.text
        // The drawing says where to look better than a lit-up house.
        if !rays.isEmpty || shape != nil { hintHouses = CellSet() }
    }

    /// The digit the board emphasizes (and its pad key with it): the armed digit, else the selected
    /// cell's value, else the digit entered last. 0 for none.
    @MainActor
    static func highlightDigit(of game: Game) -> Int {
        let single = game.multiSelection.isEmpty ? game.selected : nil
        return game.armed?.digit ?? single.map { game.value($0) } ?? game.lastDigit ?? 0
    }

    func isDealt(_ n: Candidate) -> Bool { dealing[n.cell] & Mask.bit(n.digit) != 0 }

    func isSelected(_ c: Int) -> Bool { multiSelection.isEmpty ? selected == c : multiSelection.contains(c) }

    @MainActor
    init(game: Game, mistakeMode: MistakeMode, showNoteMistakes: Bool = false, notation: NoteNotation = .standard, highlightSame: Bool,
         highlightNotes: Bool = true, highlightPeers: Bool, glass: Bool = false) {
        selected = game.selected
        multiSelection = game.multiSelection
        // With several cells selected, no one cell's digit or peers stands out.
        let single = multiSelection.isEmpty ? game.selected : nil
        highlightDigit = Self.highlightDigit(of: game)
        peers = single.map { Geometry.peerSets[$0] } ?? CellSet()
        // A digit held a move (`Game.unrevealed`) isn't shown as a conflict yet. Notes still go red
        // for it: any digit, right or wrong, makes its peers' copies stale, so that gives nothing away.
        conflicts = mistakeMode == .off ? [] : game.shownConflicts
        for n in game.deal?.order ?? [] { dealing[n.cell] |= Mask.bit(n.digit) }
        let values = game.values, notes = game.notes
        clashingNotes = mistakeMode == .off || !showNoteMistakes
            ? Array(repeating: 0, count: 81)
            : (0..<81).map { BoardRules.clashingNotes(at: $0, values: values, notes: notes) }
        self.mistakeMode = mistakeMode
        self.notation = notation
        self.highlightSame = highlightSame
        self.highlightNotes = highlightNotes
        self.highlightPeers = highlightPeers
        self.glass = glass && GlassHighlights.isAvailable
        if game.spotlightActive, let sp = game.spotlight, sp.cells.count < 81 { spotlight = sp.cells }
        if let f = game.focus { spotlight = f.area }
        if let c = game.coach, game.hint == nil {
            clash = c.clash
            if let h = c.clashHouse { clashHouse = Geometry.houseSets[h] }
        }

        if game.hint == nil, let m = game.guidedMove {
            // Guided mode: one digit at a time. No house tint: a player learns to spot a box with
            // one cell left, and a lit-up box hides that.
            fromGuide = true
            drawingKey = "guided\(game.guidedMoveCount)"
            show(m, m.items.filter { $0.digit == m.digit })
            return
        }
        if game.hint == nil, let g = game.guide, game.drillState == .searching {
            // A tutorial: the move as a hint would draw it at its answer, but without its placements
            // (the player makes them) or the notes already taken out.
            fromGuide = true
            drawingKey = "tutorial" + g.explanation
            show(GuideMove(g, values: values, notes: notes), g.eliminations.filter { notes[$0.cell] & Mask.bit($0.digit) != 0 })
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
            reveal(GuideMove(s, values: values, notes: notes), h.level)
        case .move(let m):
            reveal(m, h.level)
        }
        if hintOnBoard {
            self.highlightSame = false
            self.highlightNotes = false
            self.highlightPeers = false
        }
    }
}
