import SudokuCore

/// The part of the board a step of the introduction is about: `area` is lit and the rest grayed, and
/// only `cells` take input.
struct BoardFocus: Equatable {
    var area: CellSet
    var cells: CellSet
}
