import SwiftUI

/// "Try it yourself": the three Smart Entry examples, one after another, for the player to do.
/// Any entry finishes a try; Start Over resets it.
struct SmartEntryPracticeView: View {
    static let tries: [(demo: SmartEntryDemo, prompt: String)] = [
        (.house, "The 4 is chosen on the notes pad. Tap the 4s out of the row until one is left, then tap that last one."),
        (.cell, "The middle cell is selected. Tap 2 and 8 on the notes pad to remove them, then tap 5."),
        (.doubleTap, "The 7 is chosen on the notes pad. Double-tap the empty cell in the middle."),
    ]

    @State private var step = 0
    @State private var board = SmartEntryPracticeBoard(tries[0].demo)

    var done: Bool { board.entries > 0 }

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
