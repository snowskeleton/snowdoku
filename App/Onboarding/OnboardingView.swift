import SwiftUI

/// The app's first screen until it's been finished: what the player knows, a lesson to match on a real
/// board (`OnboardingLesson`), and the play style. It has no way out but the end.
struct OnboardingView: View {
    /// Called with the introduction finished.
    let onDone: () -> Void

    private enum Page { case level, lesson(OnboardingLesson), help, style }
    @State private var level: OnboardingLevel?
    @State private var page = Page.level
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
            switch page {
            case .level: OnboardingLevelView(choose: start)
            case .lesson(let lesson):
                OnboardingLessonView(lesson: lesson, back: restart) { show(lesson.level == .familiar ? .help : .style) }
            case .help: OnboardingHelpView(back: restart) { show(.style) }
            case .style: OnboardingStyleView(back: restart, finish: finish)
            }
        }
        .transition(reduceMotion ? .opacity : .push(from: .trailing))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { GlassBackground() }
        #if os(macOS)
        .frame(minWidth: 520, minHeight: 640)
        #endif
        .onAppear { Metrics.onboardingStep("level", nil) }
        #if DEBUG
        .task { applyDebugArguments() }
        #endif
    }

    private func start(_ l: OnboardingLevel) {
        level = l
        l.save()
        Metrics.onboardingStarted(l)
        show(l == .expert ? .style : .lesson(OnboardingLesson(l)))
    }

    /// Back to the question, to answer it differently.
    private func restart() { withAnimation { page = .level } }

    private func show(_ p: Page) {
        switch p {
        case .help: Metrics.onboardingStep("help", level)
        case .style: Metrics.onboardingStep("style", level)
        case .level, .lesson: break
        }
        withAnimation { page = p }
    }

    private func finish(_ style: PlayStyle?) {
        style?.apply()
        Metrics.onboardingFinished(level)
        onDone()
    }

    #if DEBUG
    /// `-onboarding <level> [step]`: start at a level's lesson, `step` steps in, or at `help` or `style`.
    private func applyDebugArguments() {
        let args = ProcessInfo.processInfo.arguments
        guard case .level = page, let i = args.firstIndex(of: "-onboarding"), i + 1 < args.count,
              let l = OnboardingLevel(rawValue: args[i + 1]) else { return }
        start(l)
        guard i + 2 < args.count else { return }
        switch args[i + 2] {
        case "help": page = .help
        case "style": page = .style
        default:
            if case .lesson(let lesson) = page, let n = Int(args[i + 2]) { lesson.debugSkip(n, finishing: args.contains("-stepDone")) }
        }
    }
    #endif
}
