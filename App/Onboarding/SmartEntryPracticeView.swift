import SwiftUI

/// "Try it yourself": the Smart Entry examples, one after another, for the player to do.
/// Any entry finishes a try; Start Over resets it.
struct SmartEntryPracticeView: View {
    /// `hold`: the try is done only by tapping and holding.
    static let tries: [(demo: SmartEntryDemo, prompt: String, hold: Bool)] = [
        (.house, "The 4 is chosen on the notes pad. Tap the 4s out of the row until one is left, then tap that last one.", false),
        (.cell, "The middle cell is selected. Tap 2 and 8 on the notes pad to remove them, then tap 5.", false),
        (.hold, "The 8 is chosen. The second cell could be 3 or 8, so a tap only changes its note. Tap and hold it to enter the 8 anyway.", true),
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
