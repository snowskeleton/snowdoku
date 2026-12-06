import SudokuCore

/// The hand-written lessons: longer than a technique's guide, written for someone meeting the
/// technique for the first time, with pictures. One file per campaign part.
extension Technique {
    var writtenLesson: [LessonBlock]? {
        singlesLesson ?? notesLesson ?? patternsLesson ?? wingsLesson ?? chainsLesson ?? masterLesson
    }

    /// Part 1: the singles. Their pictures come from the solved grid, so they're real positions.
    private var singlesLesson: [LessonBlock]? {
        typealias D = LessonDiagram
        switch self {
        case .fullHouse:
            var houses = D()
            houses.tint(D.row(1), .house)
            houses.tint(D.col(7), .house2)
            houses.tint(D.box(6), .house3)
            var finished = D(rows: 0...2, cols: 0...2)
            finished.show(D.box(0))
            finished.tint(D.box(0), .house)
            let row = D.fullHouse(D.row(4), gap: D.cell(4, 4))
            let column = D.fullHouse(D.col(2), gap: D.cell(6, 2))
            let box = D.fullHouse(D.box(2), gap: D.cell(1, 7))
            var real = D.fullHouse(D.box(4), gap: D.cell(3, 5))
            real.rows = 0...8
            real.cols = 0...8
            real.scatter(24, seed: 7, avoiding: Set(D.box(4)))
            return [
                .heading("Rows, columns, and boxes"),
                .text("A sudoku has 9 rows, 9 columns and 9 boxes. A box is a 3 × 3 square with a thick line around it. All three are called **houses**."),
                .diagram(houses, caption: "A row (yellow), a column (blue) and a box (green)."),
                .text("**The rule:** each row, column and box gets 1 to 9, once each."),
                .diagram(finished, caption: "A finished box: every digit from 1 to 9, once each."),

                .heading("One gap left"),
                .text("If a row has 8 digits, the last cell gets the missing one. That's a **full house**, the easiest move there is."),
                .diagram(row, caption: "This row has eight digits and one empty cell."),
                .text("Count from 1 to 9 and check off what you see."),
                .checklist(present: [1, 2, 3, 4, 5, 6, 8, 9], caption: "Every digit is there except 7."),
                .diagram(row.answered(), caption: "So the gap is 7."),

                .heading("Columns and boxes work the same way"),
                .text("Here's a column:"),
                .diagram(column, caption: "It has 6, 7, 1, 5, 9, 3, 4 and 8. 2 is missing."),
                .diagram(column.answered(), caption: "The gap takes the 2."),
                .text("And a box:"),
                .diagram(box, caption: "Which digit is missing?"),
                .diagram(box.answered(), caption: "It's 8."),

                .heading("In a real puzzle"),
                .text("In a real game, nobody points it out. Scan the rows, columns and boxes for one with a single gap."),
                .diagram(real, caption: "The middle box has just one gap."),
                .diagram(real.answered(), caption: "It's missing a 3."),
                .text("Filling one gap often leaves another row, column or box with just one gap."),
                .tip("Find a row, column or box with one gap. Count 1 to 9 to find what's missing."),
            ]

        case .hiddenSingleBox:
            let blocks = D.blocking(D.cell(5, 5))
            let first = D.hiddenSingle(box: 0, digit: 5, filled: [D.cell(0, 1), D.cell(1, 2)])
            var question = D.hiddenSingle(box: 0, digit: 5, filled: [D.cell(0, 1), D.cell(1, 2)], arrows: false)
            question.questions = []
            question.tints = [:]
            question.tint(D.box(0), .house)
            let second = D.hiddenSingle(box: 8, digit: 9, filled: [D.cell(8, 6), D.cell(6, 7)])
            return [
                .heading("Follow one digit"),
                .text("Early on, nothing is almost full. So pick a **digit** and ask where it can go."),
                .text("A digit on the board blocks its row, column and box from having it again."),
                .diagram(blocks, caption: "No gray cell can be a 5."),

                .heading("Sweeping into a box"),
                .text("Find a box with no 5. Look at the 5s in the boxes next to it."),
                .diagram(question, caption: "The yellow box needs a 5. Two cells are taken."),
                .text("Each 5 blocks a row or column of the box. Cross those off, and the full cells."),
                .diagram(first, caption: "The 5s block the top row, the bottom row and the middle column. One cell is left."),
                .diagram(first.answered(), caption: "The 5 goes here."),

                .heading("Why it's called hidden"),
                .text("On its own, that cell could be several digits. The box is what tells you: its 5 has one place left. That's why it's **hidden**."),

                .heading("Another one"),
                .text("The bottom right box needs a 9."),
                .diagram(second, caption: "9s block two rows and a column. Two cells are taken. That leaves the corner."),
                .diagram(second.answered(), caption: "The 9 goes in the corner."),
                .tip("Pick a digit you see a lot. For each box without it, cross off what its copies block."),
            ]

        case .nakedSingle:
            let cell = D.cell(4, 4)
            let single = D.nakedSingle(cell)
            var solved = single.answered()
            solved.arrows = []
            var plain = D.nakedSingle(cell, arrows: false)
            plain.tints = [cell: .target]
            // This spread leaves every other cell of the box with four or more notes.
            var notes = D.nakedSingle(D.cell(1, 4), arrows: false, spread: 2)
            notes.tints = [D.cell(1, 4): .target]
            notes.questions = []
            notes.fillNotes(D.box(1))
            return [
                .heading("Look at one cell"),
                .text("A **naked single** starts from a cell. Which digits could still go in it?"),
                .text("Any digit in its row, column or box can't go there."),
                .diagram(single, caption: "The arrows bring in the digits from its row, column and box."),
                .checklist(present: Set(1...9).subtracting([7]), caption: "Every digit but 7."),
                .diagram(solved, caption: "So it's 7."),

                .heading("Count the different digits"),
                .text("Repeats count once. You need 8 different digits around the cell."),
                .diagram(plain, caption: "Same cell, no arrows. Try counting."),

                .heading("With notes"),
                .text("Later you'll write small **notes**: the digits a cell could be. Then a naked single is a cell with one note."),
                .diagram(notes, caption: "The green cell has one note, 1. So it's 1."),

                .heading("Where to look"),
                .text("Try cells where a full row, column and box meet. Cells in empty areas rarely work."),
                .tip("Pick a cell in a busy area. Cross off the digits around it. If one is left, it goes in."),
            ]

        case .hiddenSingleLine:
            let row = D.hiddenSingle(line: D.row(2), digit: 6, filled: [D.cell(2, 0), D.cell(2, 2), D.cell(2, 7)])
            var question = D.hiddenSingle(line: D.row(2), digit: 6, filled: [D.cell(2, 0), D.cell(2, 2), D.cell(2, 7)], arrows: false)
            question.questions = []
            question.tints = [:]
            question.tint(D.row(2), .house)
            let column = D.hiddenSingle(line: D.col(3), digit: 3, filled: [D.cell(0, 3), D.cell(3, 3), D.cell(8, 3)])
            return [
                .heading("The same idea, in a line"),
                .text("Ask where a digit goes in a row or column, not a box."),
                .text("Say a row needs a 6. A cell whose column or box has a 6 can't be it."),
                .diagram(question, caption: "Where does the 6 go?"),
                .diagram(row, caption: "Three 6s block a cell each through their columns. The top right 6 blocks two cells in its box."),
                .diagram(row.answered(), caption: "One cell is left. The 6 goes there."),

                .heading("Columns too"),
                .text("This column needs a 3."),
                .diagram(column, caption: "Two 3s block two cells each. The 3 on the right blocks one more."),
                .diagram(column.answered(), caption: "The 3 goes in the last cell."),

                .heading("Why lines are harder"),
                .text("A row spans three boxes, so the blockers are spread out. Go one cell at a time. Check its column and its box."),
                .tip("Pick a row or column with few gaps. For each missing digit, see which gaps it can go in."),
            ]

        default:
            return nil
        }
    }
}
