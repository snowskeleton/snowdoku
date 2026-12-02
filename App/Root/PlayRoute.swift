import SudokuCore

/// Screens pushed in the Play tab. The board is a route too, so leaving it goes back to
/// whichever list it was started from (Free Play, a chapter, Home).
enum PlayRoute: Hashable {
    case campaign
    case chapter(String)
    /// A chapter's lesson, by chapter id.
    case lesson(String)
    case freePlay
    /// The levels of one tier in Free Play.
    case freePlayTier(Difficulty)
    /// Bringing in a puzzle from a photo, a screenshot or text.
    case importPuzzle
    case game
}
