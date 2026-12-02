import Foundation

/// The practice row in the Smart Entry introduction: the same row and notes pad as a
/// `SmartEntryDemo`, played by the player. It uses a simplified Smart Entry, the version the
/// introduction teaches: tapping a note that's the last in its cell, or the last of its digit in
/// the row, enters it; any other note tap toggles the note. Holding a cell enters the chosen
/// digit whatever its notes say (`hold`).
struct SmartEntryPracticeBoard: Equatable {
    let givens: [Int: Int]
    var entered: [Int: Int] = [:]
    var notes: [Int: Set<Int>]
    /// The notes digit chosen on the pad; tapping a cell applies it.
    var armed: Int?
    /// The selected cell; tapping a pad key applies to it.
    var selected: Int?
    /// The cell entered last (for its flash), and how many entries so far.
    var lastEntry: Int?
    var entries = 0
    /// How many entries came from holding a cell or key.
    var holds = 0

    init(_ demo: SmartEntryDemo) {
        givens = demo.digits
        notes = demo.notes.mapValues(Set.init)
        armed = demo.armed
        selected = demo.selected
    }

    func value(_ c: Int) -> Int? { givens[c] ?? entered[c] }

    mutating func tapCell(_ c: Int) {
        guard value(c) == nil else { return }
        if let a = armed { toggle(a, at: c) } else { selected = selected == c ? nil : c }
    }

    mutating func tapKey(_ d: Int) {
        if let s = selected { toggle(d, at: s) } else { armed = armed == d ? nil : d }
    }

    mutating func toggle(_ d: Int, at c: Int) {
        guard value(c) == nil else { return }
        var cell = notes[c] ?? []
        if cell.contains(d) {
            let elsewhere = (0..<9).contains { $0 != c && notes[$0]?.contains(d) == true }
            if cell.count == 1 || !elsewhere { return enter(d, at: c) }
            cell.remove(d)
        } else {
            // A digit already in the row can't go here.
            guard !(0..<9).contains(where: { value($0) == d }) else { return }
            cell.insert(d)
        }
        notes[c] = cell
    }

    /// Tap and hold: the digit goes in the cell, unless the row already has it.
    mutating func hold(_ d: Int, at c: Int) {
        guard value(c) == nil, !(0..<9).contains(where: { value($0) == d }) else { return }
        enter(d, at: c)
        holds += 1
    }

    mutating func holdCell(_ c: Int) {
        if let a = armed { hold(a, at: c) } else { tapCell(c) }
    }

    /// Places the digit and clears it from the row's notes, as the game does.
    mutating func enter(_ d: Int, at c: Int) {
        entered[c] = d
        notes[c] = nil
        for i in notes.keys { notes[i]?.remove(d) }
        lastEntry = c
        entries += 1
    }
}
