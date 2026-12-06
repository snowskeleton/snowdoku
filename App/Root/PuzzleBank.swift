import Foundation
import SudokuCore

/// Puzzles bundled with the app (`Resources/Puzzles.tsv`, mined with `sudokugen bank`), already
/// rated, so new games start instantly and Impossible is playable.
enum PuzzleBank {
    /// Puzzles by tier, in file order (dailies index into it). Loaded on first use.
    static let all: [Difficulty: [BankedPuzzle]] = {
        guard let url = Bundle.main.url(forResource: "Puzzles", withExtension: "tsv") else {
            Metrics.report(BundledDataError("Puzzles.tsv")); return [:]
        }
        let text: String
        do { text = try String(contentsOf: url, encoding: .utf8) } catch { Metrics.report(BundledDataError("Puzzles.tsv", error)); return [:] }
        return Dictionary(grouping: BankedPuzzle.parse(text), by: \.difficulty)
    }()

    /// Puzzles by level, in file order.
    static let byLevel: [Level: [BankedPuzzle]] = Dictionary(grouping: all.values.joined(), by: \.level)

    static func hasPuzzles(_ d: Difficulty) -> Bool { all[d]?.isEmpty == false }
    static func hasPuzzles(_ l: Level) -> Bool { byLevel[l]?.isEmpty == false }
    static func count(_ l: Level) -> Int { byLevel[l]?.count ?? 0 }

    /// A random puzzle of the level, randomly transformed.
    static func random(_ l: Level) -> GeneratedPuzzle? {
        var rng = SystemRandomNumberGenerator()
        return byLevel[l]?.randomElement(using: &rng)?.generated(.random(using: &rng))
    }

    /// A random puzzle from all of a tier's levels: a level with puzzles, each equally likely
    /// (however many puzzles it has), then a puzzle of it, randomly transformed.
    static func random(all d: Difficulty) -> GeneratedPuzzle? {
        var rng = SystemRandomNumberGenerator()
        guard let level = Level.levels(in: d).filter(hasPuzzles).randomElement(using: &rng) else { return nil }
        return byLevel[level]?.randomElement(using: &rng)?.generated(.random(using: &rng))
    }

    /// The daily puzzle for a `DailySchedule` day: the same for everyone, whatever the engine does.
    static func daily(_ d: Difficulty, seed: UInt64) -> GeneratedPuzzle? {
        Daily.pick(from: all[d] ?? [], difficulty: d, seed: seed)
    }
}
