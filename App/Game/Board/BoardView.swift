import SwiftUI
import SudokuCore

struct BoardView: View {
    let game: Game
    @AppStorage("mistakeMode") private var mistakeMode: MistakeMode = .conflicts
    @AppStorage("highlightSame") private var highlightSame = true
    @AppStorage("highlightPeers") private var highlightPeers = true
    @AppStorage("shiftClickNotes") private var shiftClickNotes = true
    @AppStorage("rightClickRemovesNote") private var rightClickRemovesNote = true
    @AppStorage("padLayout") private var padLayout: PadLayout = .twoPads
    @AppStorage("adaptiveTaps") private var adaptiveTaps = true
    #if DEBUG
    /// `-showTapTargets YES`: tint the hit regions while a digit is armed (`TapTargetOverlay`).
    @AppStorage("showTapTargets") private var showTapTargets = false
    #endif
    /// The last point of the drag in progress, so a fast drag still reaches every cell it crosses.
    @State private var dragLast: CGPoint?
    /// The cell a long press started on; letting go enters there, in the mode the press switched to.
    @State private var pressedCell: Int?
    #if os(macOS)
    /// The click in progress, timed so holding it becomes a long press.
    @State private var click: MacClick?
    #endif

    var body: some View {
        let ctx = BoardContext(game: game, mistakeMode: mistakeMode, highlightSame: highlightSame, highlightPeers: highlightPeers)
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let cell = side / 9
            ZStack(alignment: .topLeading) {
                VStack(spacing: 0) {
                    ForEach(0..<9, id: \.self) { r in
                        HStack(spacing: 0) {
                            ForEach(0..<9, id: \.self) { col in
                                CellView(game: game, cell: r * 9 + col, ctx: ctx, size: cell)
                                    .frame(width: cell, height: cell)
                            }
                        }
                    }
                }
                GridLines()
                    .stroke(Color.primary.opacity(0.25), lineWidth: 0.5)
                GridLines(boxesOnly: true)
                    .stroke(Color.primary.opacity(0.85), lineWidth: 2)
                #if DEBUG
                if showTapTargets, adaptiveTaps, game.armed != nil {
                    TapTargetOverlay(cell: cell) { touchTarget(at: $0, cell: cell) }
                }
                #endif
            }
            .frame(width: side, height: side)
            // One tap handler for the whole board, mapped from the tap location to a cell.
            .contentShape(Rectangle())
            #if os(iOS)
            .gesture(BoardClick { p, shift, touch in
                // Touches get adaptive targets; pointer clicks stay exact.
                let c = touch ? touchTarget(at: p, cell: cell) : cellIndex(at: p, cell: cell)
                game.tapCell(c, asNote: shiftClickNotes && shift)
            })
            // A long press switches between entering values and notes, then letting go enters the
            // armed digit in the new mode (or selects, with nothing armed), like a tap.
            .gesture(BoardLongPress { press($0, cell: cell) })
            #else
            // Clicks and long presses: a zero-distance drag, so a held click can be timed.
            .simultaneousGesture(DragGesture(minimumDistance: 0, coordinateSpace: .local)
                .onChanged { macClickChanged($0, cell: cell) }
                .onEnded { macClickEnded($0, cell: cell) })
            #endif
            // Dragging applies the armed digit to every cell it crosses, or with none armed selects them.
            .boardDrag { drag($0, cell: cell) }
            .modifier(RightClick { p in
                if rightClickRemovesNote { game.removeArmedNote(at: cellIndex(at: p, cell: cell)) }
            })
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Sudoku board")
    }

    func press(_ e: BoardPressEvent, cell: CGFloat) {
        switch e {
        case let .began(p):
            pressedCell = cellIndex(at: p, cell: cell)
            game.switchEntryMode(onePad: padLayout == .onePad)
        case .ended:
            if let c = pressedCell { game.tapCell(c) }
            pressedCell = nil
        }
    }

    #if os(macOS)
    struct MacClick {
        var start: CGPoint
        var moved = false
        var timer: Task<Void, Never>?
    }

    func macClickChanged(_ v: DragGesture.Value, cell: CGFloat) {
        if click == nil {
            let start = v.startLocation
            click = MacClick(start: start, timer: Task { @MainActor in
                try? await Task.sleep(for: .seconds(BoardPressEvent.holdDuration))
                guard !Task.isCancelled, click?.moved == false else { return }
                press(.began(start), cell: cell)
            })
        }
        // Moving turns it into a drag (`boardDrag`), not a click.
        if hypot(v.translation.width, v.translation.height) >= 4 {
            click?.moved = true
            click?.timer?.cancel()
        }
    }

    func macClickEnded(_ v: DragGesture.Value, cell: CGFloat) {
        defer { click = nil }
        click?.timer?.cancel()
        if pressedCell != nil { press(.ended, cell: cell); return }
        guard click?.moved == false else { return }
        game.tapCell(cellIndex(at: v.startLocation, cell: cell),
                     asNote: shiftClickNotes && NSEvent.modifierFlags.contains(.shift))
    }
    #endif

    func drag(_ e: BoardDragEvent, cell: CGFloat) {
        switch e {
        case let .changed(start, p, shift):
            let from: CGPoint
            if let last = dragLast {
                from = last
            } else {
                game.beginStroke(at: cellIndex(at: start, cell: cell), asNote: shiftClickNotes && shift)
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

    /// The cell a finger touch at `p` means: with a digit armed, near an edge, notes tip it toward
    /// the likelier neighbour (`TapTargeting`). Otherwise, the cell under the touch.
    func touchTarget(at p: CGPoint, cell: CGFloat) -> Int {
        guard adaptiveTaps, let a = game.armed else { return cellIndex(at: p, cell: cell) }
        return TapTargeting.cell(at: p, cell: cell) { c in
            game.inSpotlight(c)
                ? TapTargeting.weight(value: game.value(c), given: game.isGiven(c), notes: game.notes[c], armed: a)
                : TapTargeting.filled
        }
    }
}
