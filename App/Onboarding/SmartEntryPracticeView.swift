import SwiftUI

/// "Try it yourself": the Smart Entry examples, one after another, for the player to do.
/// Any entry finishes a try; Start Over resets it.
struct SmartEntryPracticeView: View {
    /// `hold`: the try is done only by tapping and holding.
    static let tries: [(demo: SmartEntryDemo, prompt: String, hold: Bool)] = [
        (.house, "Tap the 4s out of the row. Then tap the last one.", false),
        (.cell, "Tap 2 and 8 to remove them. Then tap 5.", false),
        (.hold, "The second cell could be 3 or 8. Tap and hold it to put in the 8.", true),
    ]

    @State private var step = 0
    @State private var board = SmartEntryPracticeBoard(tries[0].demo)

    var done: Bool { Self.tries[step].hold ? board.holds > 0 : board.entries > 0 }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Try \(step + 1) of \(Self.tries.count)")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Start Over") { board = SmartEntryPracticeBoard(Self.tries[step].demo) }
                    .font(.subheadline)
                    .buttonStyle(.borderless)
            }
            Text(Self.tries[step].prompt)
                .font(.callout)
                .fixedSize(horizontal: false, vertical: true)
            SmartEntryPracticeBoardView(board: $board)
            HStack {
                if done {
                    Label("That's it!", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                        .font(.headline)
                    Spacer()
                    Button(step + 1 < Self.tries.count ? "Next" : "Try Again") { advance() }
                        .buttonStyle(.borderedProminent)
                } else {
                    Text(" ").font(.headline)
                }
            }
            .frame(minHeight: 36)
        }
        .padding(.vertical, 8)
    }

    func advance() {
        step = (step + 1) % Self.tries.count
        board = SmartEntryPracticeBoard(Self.tries[step].demo)
    }
}
