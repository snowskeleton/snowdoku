import SwiftUI
import SudokuCore

/// A real position from the drill bank with the technique's move drawn on the board the way a
/// hint shows it, plus its explanation. With several `levels`, one board per hint level, so the
/// move builds up in stages (where to look, the pattern, the move), each with the hint's text.
struct TechniqueExample: View {
    let drill: Drill
    var levels: [HintLevel] = [.answer]
    @State private var example: (games: [Game], step: Step)?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let example {
                ForEach(Array(zip(levels, example.games)), id: \.0) { level, game in
                    BoardView(game: game)
                        .allowsHitTesting(false)
                        .frame(maxWidth: 420)
                        .frame(maxWidth: .infinity)
                        .accessibilityHidden(true)
                    Text(level == .answer ? example.step.explanation : example.step.hintText(level))
                        .font(.subheadline)
                }
            } else {
                ProgressView().frame(maxWidth: .infinity, minHeight: 200)
            }
        }
        .padding(.vertical, 4)
        .task(id: drill) { await load() }
    }

    func load() async {
        let d = drill
        let found = await Task.detached(priority: .userInitiated) { () -> (SudokuCore.Grid, Step)? in
            guard let solution = BruteForce.solution(d.puzzle), let step = d.step() else { return nil }
            return (solution, step)
        }.value
        guard let (solution, step) = found else { return }
        let games = levels.map { level in
            let game = Game(drill: d, solution: solution, tracking: false)
            game.pauseClock()
            game.hint = HintSession(hint: .step(step, instances: 1), level: level)
            return game
        }
        example = (games, step)
    }
}
