import SudokuCore

/// One thing to do on the introduction's board: what it says, the cells it lights and takes taps in,
/// and when it's done. Every step is on the same nearly finished puzzle (`OnboardingBoard`), each
/// starting from the board the one before it left.
struct OnboardingStep: Identifiable, Equatable {
    enum Goal: Equatable {
        /// `digit` goes in `cell`, however it gets there.
        case place(digit: Int, cell: Int)
        /// `cell` holds exactly these notes.
        case note(digits: Set<Int>, cell: Int)
        /// The whole puzzle.
        case solve
    }

    /// Also its name in the metrics.
    let id: String
    let title: String
    let text: String
    /// What it says once done.
    let done: String
    let goal: Goal
    /// The cells lit around the goal's; empty lights the goal's alone.
    var area: [Int] = []
    /// Whether the goal's cell starts out selected.
    var selects = true

    /// The one cell that takes input, nil when the whole board does.
    var cell: Int? {
        switch goal {
        case .place(_, let c), .note(_, let c): c
        case .solve: nil
        }
    }

    static func steps(for level: OnboardingLevel) -> [OnboardingStep] {
        switch level {
        case .new: [row, column, box, notes, place, smart, solve]
        case .familiar: [notes, place, smart, hold]
        case .expert: []
        }
    }

    static let row = OnboardingStep(
        id: "row", title: "Every row has 1 to 9", text: "Tap the missing digit.", done: "4 was missing.",
        goal: .place(digit: 4, cell: 58), area: Geometry.houses[6])
    static let column = OnboardingStep(
        id: "column", title: "So does every column", text: "Tap the empty square, then its digit.", done: "Columns work the same way.",
        goal: .place(digit: 8, cell: 46), area: Geometry.houses[10], selects: false)
    static let box = OnboardingStep(
        id: "box", title: "And every box", text: "Fill the empty square.", done: "That's every rule in sudoku.",
        goal: .place(digit: 4, cell: 48), area: Geometry.houses[22], selects: false)
    static let notes = OnboardingStep(
        id: "notes", title: "Not sure? Take notes", text: "This square could be 1 or 2. Tap both.", done: "Small digits are notes.",
        goal: .note(digits: [1, 2], cell: 16), area: Geometry.houses[1])
    static let place = OnboardingStep(
        id: "place", title: "Place the 2", text: "Only 2 fits here. Tap it, and watch your notes.", done: "The 2 left your notes.",
        goal: .place(digit: 2, cell: 34), area: Geometry.houses[3])
    static let smart = OnboardingStep(
        id: "smart", title: "Only 1 is left", text: "Tap 1 again.", done: "Smart Entry: your note became a digit because nothing else fits.",
        goal: .place(digit: 1, cell: 16), area: Geometry.houses[16])
    static let hold = OnboardingStep(
        id: "hold", title: "Already sure?", text: "A tap would add a note. Hold 4 to place it.", done: "Holding always places the digit.",
        goal: .place(digit: 4, cell: 78), area: Geometry.houses[8])
    static let solve = OnboardingStep(
        id: "solve", title: "Finish the puzzle", text: "Stuck? Tap Hint.", done: "You solved your first sudoku.", goal: .solve)
}
