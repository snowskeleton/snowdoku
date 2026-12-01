import CoreGraphics

/// What `GridReader` made of an image: a digit per cell, the cells worth a second look, and the
/// grid as it was straightened for reading, to compare against.
struct GridReading: @unchecked Sendable {
    /// Each cell's digit, row by row; 0 where the reader saw none.
    var digits = [UInt8](repeating: 0, count: 81)
    /// Cells read with low confidence, or with marks the reader couldn't make out.
    var unsure = Set<Int>()
    /// Colored digits among black ones, left out as another app's entries rather than clues.
    var leftOut: [Int: UInt8] = [:]
    /// The grid, straightened and cropped (nil when nothing like a grid was found).
    var image: CGImage?

    /// How many digits were read.
    var count: Int { digits.reduce(0) { $0 + ($1 == 0 ? 0 : 1) } }

    /// Pairs of equal digits that share a row, column or box: a sign of a misread or a wrong crop.
    var conflicts: Int {
        var n = 0
        for a in 0..<81 where digits[a] != 0 {
            for b in (a + 1)..<81 where digits[b] == digits[a] {
                if a / 9 == b / 9 || a % 9 == b % 9 || (a / 27 == b / 27 && a % 9 / 3 == b % 9 / 3) { n += 1 }
            }
        }
        return n
    }
}
