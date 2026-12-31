import SwiftUI
import SudokuCore

/// Settings → Dealing, developer only: how fast a new game's givens and Fill's candidates arrive
/// (`Deal`), tried out on a board of its own.
struct DealSettingsView: View {
    @AppStorage(Deal.intervalKey) private var interval = Deal.defaultInterval
    @State private var game = Self.example()

    static let speeds = [10.0, 40, 80, 150, 300, 500]

    /// Offered in Debug builds, and wherever the developer's other pages are.
    static var isAvailable: Bool { BuildChannel.current == "debug" || ReportAdmin.shared.isAvailable }

    static func example() -> Game {
        let puzzle = Grid("530070000600195000098000060800060003400803001700020006060000280000419005000080079")!
        return Game(onboarding: puzzle, solution: BruteForce.solution(puzzle)!)
    }

    var body: some View {
        GlassPage(spacing: 24) {
            BoardView(game: game)
                .allowsHitTesting(false)
                .frame(maxWidth: 420)
                .frame(maxWidth: .infinity)
            GlassSection {
                Group {
                    LabeledContent("Interval", value: "\(Int(interval)) ms").monospacedDigit()
                    Slider(value: rounded, in: Deal.intervals) { Text("Interval") } onEditingChanged: { if !$0 { replay() } }
                        .labelsHidden()
                    HStack {
                        ForEach(Self.speeds, id: \.self) { s in
                            Button { interval = s; replay() } label: {
                                Text("\(Int(s))")
                                    .fontWeight(interval == s ? .bold : .regular)
                                    .frame(maxWidth: .infinity, minHeight: 32)
                                    .contentShape(.rect)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .font(.callout)
                    .lineLimit(1)
                }
                .glassRow()
                Button("Replay", action: replay)
                    .buttonStyle(GlassRowStyle())
                Button("Fill", action: fill)
                    .buttonStyle(GlassRowStyle())
            }
        }
        .navigationTitle("Dealing")
        .onAppear(perform: replay)
    }

    /// In tens, without the row of ticks a stepped slider draws.
    private var rounded: Binding<Double> {
        Binding { interval } set: { interval = ($0 / 10).rounded() * 10 }
    }

    private func replay() {
        game.clearAllNotes()
        game.deal = Deal(.givens, cells: game.givens.array)
    }

    private func fill() {
        game.clearAllNotes()
        game.dealNotes(game.fillAllNotes)
    }
}
