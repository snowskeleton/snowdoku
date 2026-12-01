import SudokuCore

/// Whether an imported grid can be played, and if not, why not.
enum ImportStatus: Equatable {
    case empty
    /// Two equal digits share a house (the cells, and a sentence naming the first pair).
    case clash(Set<Int>, String)
    /// Fewer than 17 clues: no sudoku with a single solution has fewer.
    case tooFew(Int)
    /// Still being solved.
    case checking
    case noSolution
    case multipleSolutions
    case ready(solution: Grid)

    var isReady: Bool { if case .ready = self { true } else { false } }

    /// Checks the grid: the quick checks, then a full solve (fast, but run it off the main actor).
    nonisolated static func check(_ digits: [UInt8]) -> ImportStatus {
        if let quick = quickCheck(digits) { return quick }
        switch BruteForce.analyze(Grid(cells: digits)) {
        case .none: return .noSolution
        case .multiple: return .multipleSolutions
        case .unique(let s): return .ready(solution: s)
        }
    }

    /// What's wrong with the grid at a glance (no clues, a clash, too few clues), or nil if it
    /// takes a solve to tell.
    nonisolated static func quickCheck(_ digits: [UInt8]) -> ImportStatus? {
        let count = digits.filter { $0 != 0 }.count
        if count == 0 { return .empty }
        if let (cells, text) = clash(digits) { return .clash(cells, text) }
        if count < 17 { return .tooFew(count) }
        return nil
    }

    /// Every cell whose digit repeats in a row, column or box, and a sentence about the first such pair.
    nonisolated static func clash(_ digits: [UInt8]) -> (Set<Int>, String)? {
        var cells = Set<Int>()
        var first: String?
        for a in 0..<81 where digits[a] != 0 {
            for b in (a + 1)..<81 where digits[b] == digits[a] {
                let house: String
                if a / 9 == b / 9 { house = "row \(a / 9 + 1)" }
                else if a % 9 == b % 9 { house = "column \(a % 9 + 1)" }
                else if a / 27 == b / 27 && a % 9 / 3 == b % 9 / 3 { house = "box \(a / 27 * 3 + a % 9 / 3 + 1)" }
                else { continue }
                cells.formUnion([a, b])
                if first == nil { first = "Two \(digits[a])s in \(house)." }
            }
        }
        return first.map { (cells, $0) }
    }
}
