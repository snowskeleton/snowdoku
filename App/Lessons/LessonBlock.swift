import SudokuCore

/// One piece of a lesson, top to bottom.
enum LessonBlock: Hashable {
    case heading(String)
    /// A paragraph, with inline Markdown.
    case text(String)
    case diagram(LessonDiagram, caption: String)
    /// The digits 1 to 9, with the ones in `present` crossed off and the rest circled.
    case checklist(present: Set<Int>, caption: String)
    /// The "How to spot it" box.
    case tip(String)
    /// The technique's worked example from the drill bank, shown in stages like a hint.
    case example
}

extension Technique {
    /// The lesson the campaign shows for the technique: hand-written with pictures where there is
    /// one, otherwise the technique's guide. Both end with a real example.
    var lesson: [LessonBlock] {
        (writtenLesson ?? guideLesson) + [.example]
    }

    /// The guide paragraphs as a lesson, with "How to spot it" in its box.
    private var guideLesson: [LessonBlock] {
        let spot = "**How to spot it:** "
        return guide.map { $0.hasPrefix(spot) ? .tip(String($0.dropFirst(spot.count))) : .text($0) }
    }
}
