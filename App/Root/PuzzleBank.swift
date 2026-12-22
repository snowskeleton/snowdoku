import Foundation
import SudokuCore

/// Puzzles bundled with the app (`Resources/Puzzles.tsv`, mined with `sudokugen bank`), already
/// rated, so new games start instantly and Impossible is playable.
///
/// Read through a `BankIndex`: on first use one quick pass over the file finds each line's level,
/// and only the puzzle served is parsed (parsing all ~11,000 lines took a noticeable moment on the
/// first new game).
enum PuzzleBank {
    static let index: BankIndex = {
        guard let url = Bundle.main.url(forResource: "Puzzles", withExtension: "tsv") else {
            Metrics.report(BundledDataError("Puzzles.tsv")); return BankIndex(data: Data())
        }
        do { return BankIndex(data: try Data(contentsOf: url, options: .alwaysMapped)) } catch {
            Metrics.report(BundledDataError("Puzzles.tsv", error)); return BankIndex(data: Data())
        }
    }()

    static func hasPuzzles(_ d: Difficulty) -> Bool { index.count(d) > 0 }
    static func hasPuzzles(_ l: Level) -> Bool { index.count(l) > 0 }
    static func count(_ l: Level) -> Int { index.count(l) }

    /// A random puzzle of the level, randomly transformed.
    static func random(_ l: Level) -> GeneratedPuzzle? {
        var rng = SystemRandomNumberGenerator()
        return index.random(l, using: &rng)?.generated(.random(using: &rng))
    }

    /// A random puzzle from some levels (an "All" game): a level with puzzles, each equally likely
    /// (however many puzzles it has), then a puzzle of it, randomly transformed.
    static func random(among levels: [Level]) -> GeneratedPuzzle? {
        var rng = SystemRandomNumberGenerator()
        guard let level = levels.filter(hasPuzzles).randomElement(using: &rng) else { return nil }
        return index.random(level, using: &rng)?.generated(.random(using: &rng))
    }

    /// The daily puzzle for a `DailySchedule` day: the same for everyone, whatever the engine does.
    static func daily(_ d: Difficulty, seed: UInt64) -> GeneratedPuzzle? {
        index.daily(d, seed: seed)
    }
}
