import SwiftUI
import SudokuCore

/// A step of the introduction: what to do, the board and the keys, laid out like a game. The board
/// never moves from step to step: the words above it have a fixed height.
struct OnboardingLessonView: View {
    let lesson: OnboardingLesson
    let back: () -> Void
    let finish: () -> Void

    @State private var isWide = false
    @FocusState private var focused: Bool

    /// Empty, so the board and keys look the way they come, whatever the player's own settings are
    /// (`Game.isOnboarding` does the same for the rules).
    private static let standardSettings = UserDefaults(suiteName: "net.snowskeleton.snowdoku.onboarding")!

    var body: some View {
        Group {
            if isWide {
                HStack(spacing: 24) {
                    BoardView(game: lesson.game)
                    VStack(spacing: 16) {
                        words
                        Spacer(minLength: 0)
                        keys
                    }
                    .frame(maxWidth: 360)
                }
                .padding()
            } else {
                VStack(spacing: 12) {
                    words
                    Spacer(minLength: 0)
                    BoardView(game: lesson.game)
                        .layoutPriority(2)
                    Spacer(minLength: 0)
                    keys
                        .layoutPriority(1)
                }
                .padding([.horizontal, .bottom])
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onGeometryChange(for: Bool.self) { $0.size.width > $0.size.height * 1.15 } action: { isWide = $0 }
        .environment(\.panelBarInToolbar, true)
        .defaultAppStorage(Self.standardSettings)
        .focusable()
        .focused($focused)
        .focusEffectDisabled()
        .onAppear { focused = true }
        .onKeyPress(phases: .down) { press in
            guard let d = press.characters.first?.wholeNumberValue, (1...9).contains(d), !lesson.isDone else { return .ignored }
            lesson.game.tapDigit(d, from: .keyboard(shift: false))
            return .handled
        }
        .onChange(of: lesson.game.revision) { withAnimation { lesson.check() } }
        .onChange(of: lesson.game.selected) { lesson.keepSelection() }
        .onChange(of: lesson.step, initial: true) { _, s in Metrics.onboardingStep(s.id, lesson.level) }
        .sensoryFeedback(.success, trigger: lesson.isDone) { _, done in done }
        .sensoryFeedback(.warning, trigger: lesson.slips)
    }

    var words: some View {
        VStack(spacing: 6) {
            HStack {
                OnboardingBackButton(action: back)
                Spacer()
                progress
                Spacer()
                Color.clear.frame(width: 44, height: 44)
            }
            VStack(spacing: 4) {
                Text(lesson.step.title)
                    .font(.title2.bold())
                    .accessibilityAddTraits(.isHeader)
                Text(lesson.text)
                    .font(.body)
                    .foregroundStyle(lesson.feedback == nil ? AnyShapeStyle(.primary.opacity(0.75)) : AnyShapeStyle(.red))
                    .accessibilityIdentifier("onboardingText")
                Spacer(minLength: 0)
            }
            .multilineTextAlignment(.center)
            .minimumScaleFactor(0.6)
            .frame(maxWidth: .infinity)
            .frame(height: 84)
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        }
    }

    var progress: some View {
        HStack(spacing: 6) {
            ForEach(lesson.steps.indices, id: \.self) { i in
                Capsule()
                    .fill(i <= lesson.index ? AnyShapeStyle(.tint) : AnyShapeStyle(.quaternary))
                    .frame(width: i == lesson.index ? 20 : 8, height: 8)
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Step \(lesson.index + 1) of \(lesson.steps.count)")
    }

    /// The game's own keys, with Next in their place once the step is done.
    var keys: some View {
        GameInputArea(game: lesson.game)
            .opacity(lesson.isDone ? 0 : 1)
            .disabled(lesson.isDone)
            .accessibilityHidden(lesson.isDone)
            .overlay {
                if lesson.isDone {
                    Button(action: next) {
                        Text("Next")
                            .font(.headline)
                            .frame(maxWidth: 320)
                            .padding(.vertical, 4)
                    }
                    .glassProminentButton()
                    .controlSize(.large)
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .keyboardShortcut(.defaultAction)
                    .accessibilityIdentifier("onboardingNext")
                    .transition(.opacity)
                }
            }
    }

    func next() {
        if lesson.isLast { finish() } else { withAnimation { lesson.next() } }
    }
}
