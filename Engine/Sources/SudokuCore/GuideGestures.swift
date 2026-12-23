import Foundation

/// The taps and drags that carry out a guided move.
extension GuidedSolve {
    /// A move's gestures once some of its cells are done: each path loses the done cells at its
    /// ends (a stroke must start on a cell it changes) and keeps the ones it passes through.
    public static func trim(_ gestures: [[Int]], to cells: [Int]) -> [[Int]] {
        let left = Set(cells)
        return gestures.compactMap { path in
            guard let a = path.firstIndex(where: left.contains), let b = path.lastIndex(where: left.contains) else { return nil }
            return Array(path[a...b])
        }
    }

    /// How to carry out `move` the way a player would: one tap for a digit, and for notes, drags,
    /// each a list of the cells it passes through in order (a one-cell drag is a tap). A drag
    /// changes every cell it crosses, so it joins two cells only when the straight line between
    /// them crosses no other cell the drag would change: an empty cell without the note when
    /// adding (unless a placed digit rules it out and `skipsClashes` skips those), or with the note
    /// when removing. Without `drags`, every cell is a tap.
    public static func gestures(_ move: GuideMove, values: [UInt8], notes: [DigitMask], skipsClashes: Bool, drags: Bool = true) -> [[Int]] {
        guard move.isNotes, drags else { return move.cells.map { [$0] } }
        let bit = Mask.bit(move.digit)
        let adding = move.kind == .addNotes
        let targets = Set(move.cells)
        func harmless(_ x: Int) -> Bool {
            if targets.contains(x) || values[x] != 0 { return true }
            if adding { return notes[x] & bit != 0 || (skipsClashes && BoardRules.candidates(at: x, values) & bit == 0) }
            return notes[x] & bit == 0
        }
        var left = move.cells
        var out: [[Int]] = []
        while !left.isEmpty {
            var path = [left.removeFirst()]
            while true {
                let from = path.last!
                let next = left.filter { to in crossed(from, to).allSatisfy(harmless) }
                    .min { distance(from, $0) < distance(from, $1) }
                guard let to = next else { break }
                // Targets the line crosses on the way are done too.
                let crossing = crossed(from, to)
                left.removeAll { crossing.contains($0) }
                path.append(to)
            }
            out.append(path)
        }
        return out
    }

    public static func distance(_ a: Int, _ b: Int) -> Double {
        hypot(Double(Geometry.rowOf[a] - Geometry.rowOf[b]), Double(Geometry.colOf[a] - Geometry.colOf[b]))
    }

    /// Every cell a finger drawing a straight line from the center of `a` to the center of `b`
    /// touches, with a fifth of a cell's wobble either side.
    public static func crossed(_ a: Int, _ b: Int) -> Set<Int> {
        let ax = Double(Geometry.colOf[a]) + 0.5, ay = Double(Geometry.rowOf[a]) + 0.5
        let bx = Double(Geometry.colOf[b]) + 0.5, by = Double(Geometry.rowOf[b]) + 0.5
        let n = max(1, Int((hypot(bx - ax, by - ay) * 16).rounded(.up)))
        let w = 0.2
        var out = Set<Int>()
        for i in 0...n {
            let t = Double(i) / Double(n)
            let x = ax + (bx - ax) * t, y = ay + (by - ay) * t
            for (dx, dy) in [(0.0, 0.0), (w, 0), (-w, 0), (0, w), (0, -w)] {
                let col = Int((x + dx).rounded(.down)), row = Int((y + dy).rounded(.down))
                if (0..<9).contains(col), (0..<9).contains(row) { out.insert(row * 9 + col) }
            }
        }
        return out
    }
}
