import CoreGraphics
import SudokuCore

/// Adaptive tap targets: with a digit armed, a touch near a cell's edge may go to the neighbour
/// across that edge when the neighbour is the likelier target, the way a phone keyboard quietly
/// enlarges the likely next letter. The grid never changes; only the invisible hit regions do.
///
/// Each cell gets a weight from 0 (unlikely) to 1 (likely). The boundary between two cells moves
/// toward the less likely one by `edgeBand × (difference in weight)` cell widths, so it never moves
/// more than `edgeBand`, and a touch farther than that from every edge always goes where it landed.
enum TapTargeting {
    /// How far (in cell widths) a boundary can move at most, between a weight-1 and a weight-0 cell.
    static let edgeBand: CGFloat = 0.3

    /// Weights for a big (value) digit.
    static let notedWithDigit = 1.0     // empty, and its notes include the armed digit
    static let emptyNoNotes = 0.5       // empty, no notes: no information
    static let notedWithout = 0.1       // empty, has notes, none of them the armed digit
    static let filled = 0.0             // a given or an entered value
    /// For a small (note) digit every empty cell is equally likely; only filled cells repel.
    static let emptyForNote = 0.5

    /// How likely cell content is to be the target of `armed`.
    static func weight(value: Int, given: Bool, notes: DigitMask, armed: ArmedDigit) -> Double {
        if given || value != 0 { return filled }
        if armed.small { return emptyForNote }
        if notes == 0 { return emptyNoNotes }
        return notes & Mask.bit(armed.digit) != 0 ? notedWithDigit : notedWithout
    }

    /// The cell under point `p` on a board of `cell`-point cells, before any weighting.
    static func exactCell(at p: CGPoint, cell: CGFloat) -> Int {
        min(8, max(0, Int(p.y / cell))) * 9 + min(8, max(0, Int(p.x / cell)))
    }

    /// The cell a touch at `p` goes to, given each cell's weight. Candidates are the touched cell
    /// and the neighbours across the edges it is within `edgeBand` of (diagonal at a corner); the
    /// winner has the lowest `distance − edgeBand × weight`, with distance in cell widths from `p`
    /// to the candidate (0 for the touched cell).
    static func cell(at p: CGPoint, cell size: CGFloat, weight: (Int) -> Double) -> Int {
        let touched = exactCell(at: p, cell: size)
        let r = touched / 9, c = touched % 9
        let fx = p.x / size - CGFloat(c), fy = p.y / size - CGFloat(r)
        var dxs = [0], dys = [0]
        if fx < edgeBand, c > 0 { dxs.append(-1) }
        if fx > 1 - edgeBand, c < 8 { dxs.append(1) }
        if fy < edgeBand, r > 0 { dys.append(-1) }
        if fy > 1 - edgeBand, r < 8 { dys.append(1) }
        guard dxs.count > 1 || dys.count > 1 else { return touched }

        var best = touched
        var bestCost = -edgeBand * CGFloat(weight(touched))
        for dy in dys {
            for dx in dxs where dx != 0 || dy != 0 {
                // Distance from p to the neighbour's square, in cell widths.
                let gx = dx < 0 ? fx : dx > 0 ? 1 - fx : 0
                let gy = dy < 0 ? fy : dy > 0 ? 1 - fy : 0
                let n = (r + dy) * 9 + c + dx
                let cost = hypot(gx, gy) - edgeBand * CGFloat(weight(n))
                if cost < bestCost { best = n; bestCost = cost }
            }
        }
        return best
    }
}
