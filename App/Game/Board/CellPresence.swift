import SwiftUI

/// How much of each of the 81 cells a glass shape covers, 0 (none) to 1 (the whole cell). Animatable,
/// so a cell joining or leaving a shape grows or shrinks on its own while the rest stays put.
struct CellPresence: VectorArithmetic {
    var values: [Double]

    init(_ cells: Set<Int> = []) {
        values = (0..<81).map { cells.contains($0) ? 1 : 0 }
    }

    subscript(_ c: Int) -> Double { values.indices.contains(c) ? values[c] : 0 }

    static var zero: CellPresence { CellPresence() }

    static func + (a: CellPresence, b: CellPresence) -> CellPresence {
        var r = a; for i in r.values.indices { r.values[i] += b[i] }; return r
    }

    static func - (a: CellPresence, b: CellPresence) -> CellPresence {
        var r = a; for i in r.values.indices { r.values[i] -= b[i] }; return r
    }

    mutating func scale(by rhs: Double) {
        for i in values.indices { values[i] *= rhs }
    }

    var magnitudeSquared: Double { values.reduce(0) { $0 + $1 * $1 } }
}
