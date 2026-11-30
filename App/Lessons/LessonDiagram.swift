import SudokuCore

/// A picture in a lesson: part of a board with tinted cells, digits, notes, crosses, arrows and
/// chain links. The singles pictures take every digit from one fixed solved grid (`solution`),
/// so they never contradict each other or the rules. The notes-based pictures
/// (`LessonDiagram+Spec.swift`) are schematic: they show only the notes the pattern needs.
struct LessonDiagram: Hashable {
    enum Tint: Hashable {
        /// The house the picture is about (yellow), and two more for showing several at once.
        case house, house2, house3
        /// A cell the reasoning rules out (gray).
        case ruledOut
        /// The cell the move fills (green).
        case target
        /// The pattern's cells (orange), a fin (purple), and two more chain colors.
        case pattern, fin, colorC, colorD
    }

    /// How a note is drawn: plain, or picked out by the pattern.
    enum NoteMark: Hashable {
        /// The digit the pattern is about (yellow disc), and a second one (orange).
        case key, other
        /// A fin (purple).
        case fin
        /// Chain colors: blue, green, pink, teal.
        case a, b, c, d
        /// Removed by the move (red, struck through).
        case removed
        /// Gone from the cell already but still part of the pattern (faint, dashed ring).
        case ghost
    }

    /// A chain link between two cells, or two notes. Strong links (one end must be true) are
    /// solid; weak links (the ends can't both be true) are dashed.
    struct Link: Hashable {
        var from: Int
        var fromDigit: Int?
        var to: Int
        var toDigit: Int?
        var strong = true
    }

    struct Arrow: Hashable {
        enum Kind: Hashable {
            /// From a digit along the cells it rules out (red).
            case rulesOut
            /// Draws the eye to a cell (accent).
            case points
        }
        var from: Int
        var to: Int
        var kind: Kind = .rulesOut
    }

    /// The part of the board drawn.
    var rows: ClosedRange<Int> = 0...8
    var cols: ClosedRange<Int> = 0...8
    /// Digits already on the board.
    var digits: [Int: Int] = [:]
    /// Digits the move places (drawn in green).
    var answers: [Int: Int] = [:]
    /// Empty cells marked "?".
    var questions: Set<Int> = []
    var notes: [Int: [Int]] = [:]
    var tints: [Int: Tint] = [:]
    /// Cells crossed out: the digit being followed can't go there.
    var crossed: Set<Int> = []
    /// Cells whose digit is circled: the copies doing the work.
    var rings: Set<Int> = []
    var arrows: [Arrow] = []
    /// Notes picked out, by cell and digit.
    var marks: [Int: [Int: NoteMark]] = [:]
    var links: [Link] = []
    /// Row and column numbers around the picture, so the text can name cells ("r2c5").
    var labels = false

    // MARK: The grid

    /// The solved grid every lesson picture draws from.
    static let solution: [Int] = Array("426738915537219486891564237675423891289671354143895762912357648754986123368142579")
        .map { Int(String($0))! }

    static func row(_ r: Int) -> [Int] { (0..<9).map { r * 9 + $0 } }
    static func col(_ c: Int) -> [Int] { (0..<9).map { $0 * 9 + c } }
    static func box(_ b: Int) -> [Int] { (0..<9).map { (b / 3 * 3 + $0 / 3) * 9 + b % 3 * 3 + $0 % 3 } }
    static func boxOf(_ cell: Int) -> Int { cell / 27 * 3 + cell % 9 / 3 }
    static func peers(_ cell: Int) -> Set<Int> {
        Set(row(cell / 9) + col(cell % 9) + box(boxOf(cell))).subtracting([cell])
    }
    /// Where `digit` sits in a row, column, or box of the solution.
    static func find(_ digit: Int, in cells: [Int]) -> Int { cells.first { solution[$0] == digit }! }
    static func cell(_ r: Int, _ c: Int) -> Int { r * 9 + c }

    var rowCount: Int { rows.count }
    var colCount: Int { cols.count }
    func contains(_ cell: Int) -> Bool { rows.contains(cell / 9) && cols.contains(cell % 9) }

    // MARK: Building

    /// Shows the solution's digits in these cells.
    mutating func show(_ cells: some Sequence<Int>) {
        for c in cells { digits[c] = Self.solution[c] }
    }

    mutating func tint(_ cells: some Sequence<Int>, _ t: Tint) {
        for c in cells { tints[c] = t }
    }

    /// Marks the cell the reader should solve.
    mutating func ask(_ cell: Int) {
        digits[cell] = nil
        questions.insert(cell)
        tints[cell] = .target
    }

    /// The same picture with every question answered, and the arrows and crosses kept.
    func answered() -> LessonDiagram {
        var d = self
        for q in questions { d.answers[q] = Self.solution[q] }
        d.questions = []
        return d
    }

    /// Notes for the empty cells given: every digit none of the cell's peers shows.
    mutating func fillNotes(_ cells: some Sequence<Int>) {
        for c in cells where digits[c] == nil && answers[c] == nil {
            let seen = Set(Self.peers(c).compactMap { digits[$0] ?? answers[$0] })
            notes[c] = (1...9).filter { !seen.contains($0) }
        }
    }

    /// A scattering of other digits across the board, so a picture looks like a real puzzle.
    /// Deterministic: the same `seed` always shows the same cells.
    /// Never fills a cell in `avoiding` or one whose digit is `digit` (the digit being followed).
    mutating func scatter(_ count: Int, seed: Int, avoiding: Set<Int> = [], digit: Int? = nil) {
        var x = UInt64(seed) &* 6364136223846793005 &+ 1442695040888963407
        var added = 0
        var tries = 0
        while added < count && tries < 2000 {
            tries += 1
            x = x &* 6364136223846793005 &+ 1442695040888963407
            let c = Int((x >> 33) % 81)
            guard contains(c), digits[c] == nil, !avoiding.contains(c), Self.solution[c] != digit, !questions.contains(c), answers[c] == nil else { continue }
            digits[c] = Self.solution[c]
            added += 1
        }
    }
}
