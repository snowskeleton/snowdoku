/// Where a transform sends single cells, digits and notes, and the plain symmetries a player
/// can ask for (Shuffle in the game menu).
extension GridTransform {
    /// The cell old cell `c` moves to.
    public func cell(_ c: Int) -> Int {
        let r = rowOrder.firstIndex(of: c / 9)!, col = colOrder.firstIndex(of: c % 9)!
        return transpose ? col * 9 + r : r * 9 + col
    }

    /// The new digit for old digit `d` (0 stays 0).
    public func digit(_ d: Int) -> Int { Int(digitMap[d]) }
    public func digit(_ d: UInt8) -> UInt8 { digitMap[Int(d)] }

    /// A note mask with every digit relabeled.
    public func mask(_ m: DigitMask) -> DigitMask {
        Mask.digits(m).reduce(0) { $0 | Mask.bit(digit($1)) }
    }

    public func candidate(_ x: Candidate) -> Candidate { Candidate(cell(x.cell), digit(x.digit)) }

    /// Values (or any per-cell array) moved to their new cells, digits untouched.
    public func cells<T>(_ a: [T]) -> [T] {
        var out = a
        for c in 0..<81 { out[cell(c)] = a[c] }
        return out
    }

    /// Upside down: the first row becomes the last.
    public static let flip = GridTransform(digitMap: identity.digitMap, rowOrder: Array((0..<9).reversed()), colOrder: Array(0..<9), transpose: false)
    /// Left to right: the first column becomes the last.
    public static let mirror = GridTransform(digitMap: identity.digitMap, rowOrder: Array(0..<9), colOrder: Array((0..<9).reversed()), transpose: false)
    /// A quarter turn clockwise: the first column becomes the first row.
    public static let rotate = GridTransform(digitMap: identity.digitMap, rowOrder: Array((0..<9).reversed()), colOrder: Array(0..<9), transpose: true)

    /// The same board with its digits relabeled at random (never all kept).
    public static func relabel<R: RandomNumberGenerator>(using rng: inout R) -> GridTransform {
        var digits = Array(1...9).map(UInt8.init)
        repeat { digits.shuffle(using: &rng) } while digits == Array(1...9).map(UInt8.init)
        return GridTransform(digitMap: [0] + digits, rowOrder: Array(0..<9), colOrder: Array(0..<9), transpose: false)
    }
}
