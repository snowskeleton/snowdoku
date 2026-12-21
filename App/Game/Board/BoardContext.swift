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
    /// Draw the highlighted digit's cells under glass (`GlassHighlights`) instead of tinting them:
    /// Settings → Appearance → Glass, on iOS / macOS 26.
    var glass: Bool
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
    /// The digit the rays are about, and the move's own cells, which get no cross.
    var rayDigit = 0
    var rayTargets: Set<Int> = []
    /// Guided mode's technique shape (`GuideShapeView`), also drawn for hints and tutorials.
    var shape: GuideShape?
    /// Changes when the rays or shape should draw out afresh (a new move, a hint's next level).
    var drawingKey = ""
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
        !fromGuide && (!hintHouses.isEmpty || !hintRoles.isEmpty || !hintWrong.isEmpty || !hintMissing.isEmpty || !hintGhosts.isEmpty
                       || !rays.isEmpty || shape != nil)
    }

    /// Rays or a shape to draw, and the notes they color.
    private mutating func draw(rays: [GuideRay], digit: Int, targets: Set<Int>, shape: GuideShape?, values: [UInt8]) {
        self.rays = rays
        rayDigit = digit
        rayTargets = targets
        rayNotes = GuideRays.sourceNotes(rays, digit: digit, values: values)
        if let shape {
            self.shape = shape
            rayNotes = GuideShapeView.notes(shape)
        }
    }

    /// A step's guide drawing in place of its highlights: a shape replaces them (ghosts stay), and
    /// rays keep only the move's own cell (a single's), or the pattern they explain (a hidden subset's).
    private mutating func adopt(_ d: GuideDrawing, step s: Step, arrows: Bool, values: [UInt8]) {
        let placed = Set(s.placements.map(\.cell))
        hintRoles = hintRoles.filter { d.shape == nil && (s.placements.isEmpty || placed.contains($0.key)) }
        draw(rays: d.rays, digit: d.digit, targets: Set(s.eliminations.map(\.cell)),
             shape: arrows ? d.shape : d.shape?.withoutArrows, values: values)
    }

    /// The digit the board emphasizes (and its pad key with it): the armed digit, else the selected
    /// cell's value, else the digit entered last. 0 for none.
    @MainActor
    static func highlightDigit(of game: Game) -> Int {
        let single = game.multiSelection.isEmpty ? game.selected : nil
        return game.armed?.digit ?? single.map { game.value($0) } ?? game.lastDigit ?? 0
    }

    func isSelected(_ c: Int) -> Bool { multiSelection.isEmpty ? selected == c : multiSelection.contains(c) }

    @MainActor
    init(game: Game, mistakeMode: MistakeMode, showNoteMistakes: Bool = false, highlightSame: Bool, highlightNotes: Bool = true, highlightPeers: Bool, glass: Bool = false) {
        selected = game.selected
        multiSelection = game.multiSelection
        // With several cells selected, no one cell's digit or peers stands out.
        let single = multiSelection.isEmpty ? game.selected : nil
        highlightDigit = Self.highlightDigit(of: game)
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
        self.glass = glass && GlassHighlights.isAvailable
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
            drawingKey = "guided\(game.guidedMoveCount)"
            draw(rays: m.rays, digit: m.digit, targets: m.kind == .place ? [] : Set(m.cells), shape: m.shape, values: values)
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
            // Drawn the way guided mode draws it, when it has a guide drawing: the pattern framed, with
            // arrows to what it takes out (or a single's reasons crossing cells off).
            if let d = GuideDrawing(g, values: values, notes: notes, ruledOut: game.journal.ruledOut) {
                drawingKey = "tutorial" + g.explanation
                adopt(d, step: g, arrows: true, values: values)
            }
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
            // From the pattern on, drawn the way guided mode draws it: a single's reasons, or the
            // technique's shape (its arrows, which point at what comes out, only with the answer).
            if h.level >= .pattern, let d = GuideDrawing(s, values: values, notes: notes, ruledOut: game.journal.ruledOut) {
                drawingKey = "hint\(h.level.rawValue)" + s.explanation
                hintHouses = CellSet()
                adopt(d, step: s, arrows: h.level >= .answer, values: values)
            }
        }
        if hintOnBoard {
            self.highlightSame = false
            self.highlightNotes = false
            self.highlightPeers = false
        }
    }
}
