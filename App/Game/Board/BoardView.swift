import SwiftUI
import SudokuCore

struct BoardView: View {
    let game: Game
    @AppStorage("mistakeMode") private var mistakeMode: MistakeMode = .conflicts
    @AppStorage("showNoteMistakes") private var showNoteMistakes = true
    @AppStorage("highlightSame") private var highlightSame = true
    @AppStorage("highlightPeers") private var highlightPeers = true
    @AppStorage("shiftClickNotes") private var shiftClickNotes = true
    @AppStorage("rightClickRemovesNote") private var rightClickRemovesNote = true
    @AppStorage("padLayout") private var padLayout: PadLayout = .standard
    /// The last point of the drag in progress, so a fast drag still reaches every cell it crosses.
    @State private var dragLast: CGPoint?
    #if os(iOS)
    /// The cell a long press started on; letting go enters there, in the mode the press switched to.
    @State private var pressedCell: Int?
    #endif

    var body: some View {
        let ctx = BoardContext(game: game, mistakeMode: mistakeMode, showNoteMistakes: showNoteMistakes, highlightSame: highlightSame, highlightPeers: highlightPeers)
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
            }
            .frame(width: side, height: side)
            // One tap handler for the whole board, mapped from the tap location to a cell.
            .contentShape(Rectangle())
            #if os(iOS)
            .gesture(BoardClick { p, shift in
                game.tapCell(cellIndex(at: p, cell: cell), asNote: shiftClickNotes && shift)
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
            .modifier(RightClick { p in
                if rightClickRemovesNote { game.removeArmedNote(at: cellIndex(at: p, cell: cell)) }
            })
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
        min(8, max(0, Int(p.y / cell))) * 9 + min(8, max(0, Int(p.x / cell)))
    }
}
