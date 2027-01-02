import SwiftUI
import SudokuCore

struct BoardView: View {
    let game: Game
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage("mistakeMode") private var mistakeMode: MistakeMode = .conflicts
    @AppStorage("showNoteMistakes") private var showNoteMistakes = true
    @AppStorage("noteNotation") private var notation: NoteNotation = .standard
    @AppStorage("highlightSame") private var highlightSame = true
    @AppStorage("highlightNotes") private var highlightNotes = true
    @AppStorage("highlightPeers") private var highlightPeers = true
    @AppStorage(GlassHighlights.key) private var glass = true
    @AppStorage("shiftClickNotes") private var shiftClickNotes = true
    @AppStorage("padLayout") private var padLayout: PadLayout = .standard
    @AppStorage("adaptiveTaps") private var adaptiveTaps = true
    #if DEBUG
    /// `-showTapTargets YES`: tint the hit regions while a digit is armed (`TapTargetOverlay`).
    @AppStorage("showTapTargets") private var showTapTargets = false
    #endif
    /// The last point of the drag in progress, so a fast drag still reaches every cell it crosses.
    @State private var dragLast: CGPoint?
    #if os(iOS)
    /// The cell a long press started on; letting go enters there, in the mode the press switched to.
    @State private var pressedCell: Int?
    #endif

    var body: some View {
        let ctx = BoardContext(game: game, mistakeMode: mistakeMode, showNoteMistakes: showNoteMistakes, notation: notation,
                               highlightSame: highlightSame, highlightNotes: highlightNotes, highlightPeers: highlightPeers, glass: glass)
        let cells = ctx.cells(game)
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let cell = side / 9
            ZStack(alignment: .topLeading) {
                // Under the cells, so digits and notes sit on the glass.
                if ctx.glass {
                    GlassHighlights(digit: ctx.highlightDigit, cells: cells, origin: ctx.selected ?? 40, isStroking: game.isStroking, side: side)
                }
                VStack(spacing: 0) {
                    ForEach(0..<9, id: \.self) { r in
                        HStack(spacing: 0) {
                            ForEach(0..<9, id: \.self) { col in
                                CellView(game: game, cell: r * 9 + col, ctx: cells[r * 9 + col], size: cell, isStroking: game.isStroking)
                                    .equatable()
                                    .frame(width: cell, height: cell)
                            }
                        }
                    }
                }
                .overlayPreferenceValue(DealtNote.Key.self) { notes in
                    if let deal = game.deal {
                        DealView(game: game, deal: deal, glass: ctx.glass, side: side, notes: notes)
                            .id(deal.id)
                    }
                }
                GridLines()
                    .stroke(Color.primary.opacity(0.25), lineWidth: 0.5)
                GridLines(boxesOnly: true)
                    .stroke(Color.primary.opacity(0.85), lineWidth: 2)
                if !ctx.links.isEmpty { LinkArrows(links: ctx.links, cell: cell) }
                // Guided mode, hints and tutorials: where each crossed-off cell is ruled out from, or a
                // technique's shape. A new move (or hint level) draws anew.
                if !ctx.rays.isEmpty, game.deal == nil {
                    GuideRays(rays: ctx.rays, filled: game.values.map { $0 != 0 }, noted: game.notes.map { $0 != 0 },
                              targets: ctx.rayTargets, cell: cell)
                        .id(ctx.drawingKey)
                }
                if let sh = ctx.shape, game.deal == nil {
                    GuideShapeView(shape: sh, occupied: (0..<81).map { game.values[$0] != 0 || game.notes[$0] != 0 }, cell: cell)
                        .id(ctx.drawingKey)
                }
                // Guided mode: the next gesture, acted out. A new gesture is a new finger.
                if game.hint == nil, game.deal == nil, game.guidedMove != nil, let path = game.guidedGestures.first {
                    GuideFinger(path: path, hold: game.guidedHold, cell: cell)
                        .id(path.map(String.init).joined(separator: ",") + (game.guidedHold ? "h" : "") + "\(game.guidedMove?.digit ?? 0)")
                }
                #if DEBUG
                if showTapTargets, adaptiveTaps, game.armed != nil {
                    TapTargetOverlay(cell: cell) { touchTarget(at: $0, cell: cell) }
                }
                #endif
            }
            .frame(width: side, height: side)
            // Solid under the cells, so the screen's colors stop at the board's edge.
            .background(colorScheme == .dark ? Color.black : Color.white)
            // One tap handler for the whole board, mapped from the tap location to a cell.
            .contentShape(Rectangle())
            #if os(iOS)
            .gesture(BoardClick { p, shift, touch in
                // Finger taps get adaptive targets; pointer clicks stay exact.
                let c = touch ? touchTarget(at: p, cell: cell) : cellIndex(at: p, cell: cell)
                game.tapCell(c, asNote: shiftClickNotes && shift)
            })
            // A long press switches between entering values and notes, then letting go enters the
            // armed digit in the new mode (or selects, with nothing armed), like a tap. On the smart
            // pad it enters the armed digit as a digit (`Game.holdDigit`).
            .gesture(BoardLongPress { press($0, cell: cell) })
            #else
            .onTapGesture(coordinateSpace: .local) { p in
                game.tapCell(cellIndex(at: p, cell: cell), asNote: shiftClickNotes && NSEvent.modifierFlags.contains(.shift))
            }
            #endif
            // Dragging enters the armed digit as a note in every cell it crosses, or with none armed selects them.
            .boardDrag { drag($0, cell: cell) }
            // Numbers being dealt can't be skipped.
            .allowsHitTesting(game.deal == nil)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Sudoku board")
    }

    #if os(iOS)
    func press(_ e: BoardPressEvent, cell: CGFloat) {
        switch e {
        case let .began(p):
            let c = cellIndex(at: p, cell: cell)
            // On the smart pad, holding a cell enters the armed digit there as a digit, whatever
            // Smart Entry would make of a tap; the release does nothing more.
            if let a = game.armed, game.holdDigit(a.digit, at: c) { return }
            pressedCell = c
            game.switchEntryMode(onePad: padLayout == .onePad)
        case .ended:
            if let c = pressedCell { game.tapCell(c) }
            pressedCell = nil
        }
    }
    #endif

    func drag(_ e: BoardDragEvent, cell: CGFloat) {
        switch e {
        case let .changed(start, p, _):
            let from: CGPoint
            if let last = dragLast {
                from = last
            } else {
                game.beginStroke(at: cellIndex(at: start, cell: cell), onePad: padLayout == .onePad)
                from = start
            }
            // Walk the segment in quarter-cell steps; points off the board touch nothing.
            let steps = max(1, Int((hypot(p.x - from.x, p.y - from.y) / (cell / 4)).rounded(.up)))
            for i in 1...steps {
                let t = CGFloat(i) / CGFloat(steps)
                let q = CGPoint(x: from.x + (p.x - from.x) * t, y: from.y + (p.y - from.y) * t)
                guard q.x >= 0, q.y >= 0, q.x < cell * 9, q.y < cell * 9 else { continue }
                game.extendStroke(to: cellIndex(at: q, cell: cell))
            }
            dragLast = p
        case .ended:
            game.endStroke()
            dragLast = nil
        }
    }

    func cellIndex(at p: CGPoint, cell: CGFloat) -> Int {
        TapTargeting.exactCell(at: p, cell: cell)
    }

    /// The cell a finger tap at `p` means: with a digit armed, near an edge, notes tip it toward the
    /// likelier neighbour (`TapTargeting`). Otherwise, the cell under the finger.
    func touchTarget(at p: CGPoint, cell: CGFloat) -> Int {
        guard adaptiveTaps, let a = game.armed else { return cellIndex(at: p, cell: cell) }
        // Guided, a tap near the edge of a cell the guide wants goes to it.
        let wanted = game.guidedMove.flatMap { $0.digit == a.digit ? Set($0.cells) : nil } ?? []
        return TapTargeting.cell(at: p, cell: cell) { c in
            guard game.inSpotlight(c) else { return TapTargeting.filled }
            let w = TapTargeting.weight(value: game.value(c), given: game.isGiven(c), notes: game.notes[c], armed: a)
            if wanted.isEmpty || w == TapTargeting.filled { return w }
            return wanted.contains(c) ? 1 : min(w, TapTargeting.notedWithout)
        }
    }
}
