import Observation
import SudokuCore

/// The introduction's board and where the player is on it. The board is a real `Game`, so taps, notes,
/// holds and Smart Entry do exactly what they'll do in play. A step takes input only in its own cell,
/// and an entry that isn't part of it is taken straight back, with the reason.
@Observable @MainActor
final class OnboardingLesson {
    let level: OnboardingLevel
    let steps: [OnboardingStep]
    let game: Game
    private(set) var index = 0
    /// The current step is done, waiting for Next.
    private(set) var isDone = false
    /// Why the last entry was taken back.
    private(set) var feedback: String?
    /// Counts entries taken back, for their haptic.
    private(set) var slips = 0
    /// The game's revision after an entry was taken back, which isn't an entry to judge.
    private var takenBack: Int?

    var step: OnboardingStep { steps[index] }
    var isLast: Bool { index == steps.count - 1 }
    var text: String { isDone ? step.done : feedback ?? step.text }

    init(_ level: OnboardingLevel) {
        self.level = level
        steps = OnboardingStep.steps(for: level)
        game = Game(onboarding: OnboardingBoard.start(for: level), solution: OnboardingBoard.solution)
        if !steps.isEmpty { begin() }
    }

    func next() {
        guard isDone, !isLast else { return }
        index += 1
        begin()
    }

    private func begin() {
        isDone = false
        feedback = nil
        game.clearSelection()
        guard let c = step.cell else { game.focus = nil; return }
        game.focus = BoardFocus(area: CellSet(step.area + [c]), cells: CellSet([c]))
        if step.selects { game.selected = c }
    }

    /// A step that starts with its cell selected keeps it selected: a tap on it would put it away, and the
    /// next digit would go nowhere.
    func keepSelection() {
        if !isDone, step.selects, let c = step.cell, game.selected == nil, game.armed == nil { game.selected = c }
    }

    #if DEBUG
    /// Plays the first `n` steps, and with `finishing` the one after too (`-stepDone`).
    func debugSkip(_ n: Int, finishing: Bool) {
        for i in 0..<min(n + (finishing ? 1 : 0), steps.count) {
            switch step.goal {
            case let .place(d, c): game.holdDigit(d, at: c)
            case let .note(digits, c): for d in digits.sorted() { game.toggleNote(d, at: c, kind: .auto) }
            case .solve: for c in 0..<81 where game.value(c) == 0 { game.holdDigit(game.solution[c], at: c) }
            }
            check()
            if i < n { next() }
        }
    }
    #endif

    /// Called after every change to the board.
    func check() {
        guard !isDone, game.revision != takenBack else { return }
        if isMet {
            isDone = true
            feedback = nil
            game.clearSelection()
            // Nothing more to enter until Next.
            if let f = game.focus { game.focus = BoardFocus(area: f.area, cells: CellSet()) }
        } else if let slip {
            slips += 1
            game.undo()
            feedback = slip
            takenBack = game.revision
        } else {
            feedback = nil
        }
    }

    private var isMet: Bool {
        switch step.goal {
        case let .place(d, c): game.value(c) == d
        case let .note(digits, c): game.value(c) == 0 && game.notes[c] == mask(digits)
        case .solve: game.isComplete
        }
    }

    /// What's wrong with the cell's entry, nil if nothing is. Finishing the puzzle allows anything, as a game does.
    private var slip: String? {
        guard let c = step.cell else { return nil }
        let v = game.value(c)
        if v != 0 {
            if case .note = step.goal { return "Tap, don't hold." }
            return reason(v, at: c)
        }
        let allowed: DigitMask = switch step.goal {
        case let .note(digits, _): mask(digits)
        // Notes from an earlier step, and the digit's own note before a hold.
        case .place, .solve: BoardRules.candidates(at: c, game.values)
        }
        let extra = game.notes[c] & ~allowed
        return (1...9).first { extra & Mask.bit($0) != 0 }.map { reason($0, at: c) }
    }

    private func reason(_ d: Int, at c: Int) -> String {
        for (h, name) in zip(Geometry.housesOfCell[c], ["row", "column", "box"])
        where Geometry.houses[h].contains(where: { $0 != c && game.value($0) == d }) {
            return "This \(name) already has \(Geometry.aDigit(d))."
        }
        return "Not \(d)."
    }

    private func mask(_ digits: Set<Int>) -> DigitMask { digits.reduce(0) { $0 | Mask.bit($1) } }
}
