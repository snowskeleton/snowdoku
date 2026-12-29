import SudokuCore

/// The introduction's puzzle, picked by search so that each step works by the game's real rules: a
/// row, a column and a box with one cell left, a cell that can only be narrowed to 1 or 2, the 2 that
/// settles it, and a cell a tap can't prove, with singles finishing the rest
/// (`OnboardingLessonTests`).
enum OnboardingBoard {
    static let puzzle = Grid("321964875649785300857102690134596708965278003702013956273601589410809237598027060")!
    static let solution = Grid("321964875649785312857132694134596728965278143782413956273641589416859237598327461")!

    /// The puzzle with the rows, columns and boxes steps already done, for players who know the rules.
    static func start(for level: OnboardingLevel) -> Grid {
        var g = puzzle
        guard level != .new else { return g }
        for s in [OnboardingStep.row, .column, .box] {
            if case let .place(d, c) = s.goal { g[c] = d }
        }
        return g
    }
}
