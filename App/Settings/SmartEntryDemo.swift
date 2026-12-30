import Foundation

/// The script of one Smart Entry example, played by `SmartEntryDemoView`: a row of the board, the
/// notes pad under it, and the taps a fingertip makes. Each tap removes one note; the last tap is
/// on the last note left, and enters it as a digit, or is a hold that enters a digit anyway.
struct SmartEntryDemo {
    /// One tap: removes `digit` from `cell`'s notes, or adds it (`adds`). On the pad (`onKey`) or
    /// on the cell itself.
    struct Tap {
        let time: Double
        let cell: Int
        let digit: Int
        let onKey: Bool
        var adds = false
        /// Tap and hold: the digit goes in once the hold is long enough (`holdTime`).
        var hold = false
    }

    /// How long the fingertip holds before a hold's digit goes in, as on the board.
    static let holdTime = 0.6

    /// Givens in the row (column index 0–8 → digit).
    let digits: [Int: Int]
    /// The row's notes at the start.
    let notes: [Int: [Int]]
    /// The notes digit armed on the pad (tapping cells applies it), if any.
    let armed: Int?
    /// The selected cell (tapping pad keys applies to it), if any.
    let selected: Int?
    let taps: [Tap]
    /// Seconds before it starts again.
    let loop: Double
    let accessibilityLabel: String
    /// The notes pad under the row.
    var showsPad = true
    /// The armed digit's cells are lit.
    var highlights = true
    /// The digit going in takes its notes out of the row.
    var sweeps = false

    /// Size in cells: the row, a gap with the pad's label, and the pad.
    static let width = 9.0, height = 2.6
    /// How tall this one is, with or without the pad.
    var shownHeight: Double { showsPad ? Self.height : 1 }
    static let padTop = 1.6, keyHeight = 0.9

    /// The last tap: the note it lands on goes in as a digit.
    var entry: Tap { taps[taps.count - 1] }
    /// When the digit goes in: at the last tap, or once its hold is long enough.
    var entryTime: Double { entry.time + (entry.hold ? Self.holdTime : 0) }

    /// Tap the 4 out of every other cell in the row, and the last 4 left goes in.
    static let house: SmartEntryDemo = {
        let taps = [(1.2, 1), (2.1, 3), (3.0, 8), (4.3, 6)]
        return SmartEntryDemo(
            digits: [0: 7, 2: 2, 4: 9, 7: 1],
            notes: [1: [3, 4, 6], 3: [4, 5], 5: [3, 8], 6: [4, 6, 8], 8: [4, 5, 6]],
            armed: 4, selected: nil,
            taps: taps.map { Tap(time: $0.0, cell: $0.1, digit: 4, onKey: false) },
            loop: 7.6,
            accessibilityLabel: "A finger taps the 4 out of three cells in the row, then taps the last 4. It goes in.")
    }()

    /// Tap the other notes out of a cell, then its last note, and that note goes in.
    static let cell: SmartEntryDemo = {
        let taps = [(1.2, 2), (2.2, 8), (3.5, 5)]
        return SmartEntryDemo(
            digits: [0: 6, 2: 9, 5: 4, 7: 3],
            notes: [1: [1, 2], 3: [1, 5, 7], 4: [2, 5, 8], 6: [2, 7, 8], 8: [1, 8]],
            armed: nil, selected: 4,
            taps: taps.map { Tap(time: $0.0, cell: 4, digit: $0.1, onKey: true) },
            loop: 6.8,
            accessibilityLabel: "A cell has notes 2, 5 and 8. A finger taps 2 and 8 away, then taps 5. It goes in.")
    }()

    /// The 8 is chosen, and the second cell could be 3 or 8: a tap would only take the note out.
    /// Holding the cell enters the 8 anyway.
    static let hold: SmartEntryDemo = SmartEntryDemo(
        digits: [0: 5, 2: 1, 4: 7, 7: 2],
        notes: [1: [3, 8], 3: [4, 8, 9], 5: [3, 6], 6: [4, 6, 9], 8: [3, 8, 9]],
        armed: 8, selected: nil,
        taps: [Tap(time: 1.4, cell: 1, digit: 8, onKey: false, hold: true)],
        loop: 5.2,
        accessibilityLabel: "A finger holds a cell with notes 3 and 8. The 8 goes in.")

    /// Where a tap lands, in cells.
    func point(_ tap: Tap) -> CGPoint {
        tap.onKey ? CGPoint(x: Double(tap.digit) - 0.5, y: Self.padTop + Self.keyHeight / 2)
                  : CGPoint(x: Double(tap.cell) + 0.5, y: 0.5)
    }

    /// When `digit` leaves `cell`'s notes (removed, or swept away by the entry), if it does.
    func removal(of digit: Int, in cell: Int) -> Double? {
        if let tap = taps.first(where: { $0.cell == cell && $0.digit == digit && !$0.adds }) { return tap.time }
        return cell == entry.cell || sweeps && digit == entry.digit ? entryTime : nil
    }

    /// When a tap adds `digit` to `cell`'s notes, if one does.
    func addition(of digit: Int, in cell: Int) -> Double? {
        taps.first(where: { $0.cell == cell && $0.digit == digit && $0.adds })?.time
    }

    /// Every note `cell` shows at some point: its starting notes and any a tap adds.
    func allNotes(_ cell: Int) -> [Int] {
        let added = taps.filter { $0.adds && $0.cell == cell }.map(\.digit)
        return Array(Set((notes[cell] ?? []) + added)).sorted()
    }

    // MARK: The fingertip

    struct Finger {
        var point: CGPoint
        var opacity: Double
        /// 0 hovering, 1 pressed down.
        var press: Double
    }

    /// Where the fingertip is at `t`: it drifts in, glides between taps, and drifts away.
    func finger(at t: Double, smooth: Bool) -> Finger {
        let rest = CGPoint(x: 0.8, y: 0.9)
        let points = taps.map(point)
        func ease(_ x: Double) -> Double {
            let x = min(max(x, 0), 1)
            return smooth ? x * x * (3 - 2 * x) : (x < 0.5 ? 0 : 1)
        }
        func lerp(_ a: CGPoint, _ b: CGPoint, _ u: Double) -> CGPoint {
            CGPoint(x: a.x + (b.x - a.x) * u, y: a.y + (b.y - a.y) * u)
        }
        var point: CGPoint, opacity = 1.0
        if t < taps[0].time {
            let from = CGPoint(x: points[0].x + rest.x, y: points[0].y + rest.y)
            point = lerp(from, points[0], ease((t - 0.4) / (taps[0].time - 0.55 - 0.4)))
            opacity = min(max((t - 0.2) / 0.3, 0), 1)
        } else if let i = taps.indices.last(where: { taps[$0].time <= t }), i < taps.count - 1 {
            let start = taps[i].time + 0.2, end = taps[i + 1].time - 0.15
            point = lerp(points[i], points[i + 1], ease((t - start) / (end - start)))
        } else {
            let u = ease((t - entryTime - 0.6) / 0.6)
            let last = points[points.count - 1]
            point = lerp(last, CGPoint(x: last.x + rest.x, y: last.y + rest.y), u)
            opacity = 1 - u
        }
        let press = taps.map { tap -> Double in
            // A hold keeps the fingertip pressed down until the digit goes in.
            let x = tap.hold && t > tap.time ? max(0, t - tap.time - Self.holdTime) : t - tap.time
            return x < 0 ? max(0, 1 + x / 0.1) : max(0, 1 - x / 0.18)
        }.max() ?? 0
        return Finger(point: point, opacity: opacity, press: press)
    }
}
