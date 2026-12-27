import SwiftUI
import Testing
@testable import Snowdoku

/// The glass's shape as a cell leaves it. The rest of its box keeps the piece on screen, so whatever
/// is still drawn for the leaving cell shows.
@Suite struct CellTilesShapeTests {
    /// How wide a cell's tile is drawn, 0 for none, with that much of the cell present.
    func width(_ presence: Double) -> CGFloat {
        var cells = CellPresence()
        cells.values[0] = presence
        let path = CellTilesShape(presence: cells).path(in: CGRect(x: 0, y: 0, width: 398, height: 398))
        return path.isEmpty ? 0 : path.boundingRect.width
    }

    /// A tile only ever shrinks as its cell goes, and once gone it stays gone. It used to turn inside
    /// out below the size of its insets and grow back to a 3 pt square: a flash in every cell that lost
    /// its glass, once as it went and again when the spring swung back to 0.2% of the cell.
    @Test func aLeavingCellOnlyShrinks() {
        let widths = stride(from: 1.0, through: 0, by: -0.001).map(width)
        #expect(widths[0] > 40)
        #expect(zip(widths, widths.dropFirst()).allSatisfy { $0 >= $1 })
        #expect(width(0.002) == 0)
    }
}
