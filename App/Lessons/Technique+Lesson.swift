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
                .text("A sudoku board has 81 cells in 9 rows, 9 columns, and 9 boxes. The boxes are the 3 × 3 squares with the thick lines around them. Rows, columns, and boxes are all called **houses**, and every house follows the same rule."),
                .diagram(houses, caption: "One row (yellow), one column (blue) and one box (green). Each one is a house."),
                .text("**The rule:** when the puzzle is finished, every house holds each digit from 1 to 9 exactly once. No digit appears twice in a house, and none is left out."),
                .diagram(finished, caption: "A finished box: every digit from 1 to 9, once each."),

                .heading("One gap left"),
                .text("Because every house needs all nine digits, a house with eight of them filled in has only one digit left to place and only one cell to put it in. That's a **full house**. It's the easiest move in sudoku, and a good one to look for first."),
                .diagram(row, caption: "This row has eight digits and one empty cell."),
                .text("To find the missing digit, go from 1 to 9 and check off each one you can see in the row."),
                .checklist(present: [1, 2, 3, 4, 5, 6, 8, 9], caption: "Every digit is there except 7."),
                .diagram(row.answered(), caption: "So the empty cell has to be a 7."),

                .heading("Columns and boxes work the same way"),
                .text("Any house can be the one with a single gap. Here's a column, read from top to bottom:"),
                .diagram(column, caption: "The column has 6, 7, 1, 5, 9, 3, 4, and 8. The missing digit is 2."),
                .diagram(column.answered(), caption: "The gap takes the 2."),
                .text("And a box. Read it in any order you like, as long as you see all eight digits."),
                .diagram(box, caption: "Which digit from 1 to 9 is missing here?"),
                .diagram(box.answered(), caption: "The missing digit is 8."),

                .heading("In a real puzzle"),
                .text("A real board is full of digits and gaps, and the house you want won't be pointed out. Sweep across the board: each row, then each column, then each box, looking for a house with only one empty cell."),
                .diagram(real, caption: "Most houses here still have several gaps. The middle box has only one."),
                .diagram(real.answered(), caption: "The box is missing a 3, so the 3 goes in."),
                .text("Every cell sits in a row, a column, and a box at the same time. So filling one gap can leave another house with a single gap, and one full house often leads straight to the next."),
                .tip("Look for a house with exactly one empty cell. Count from 1 to 9 to find the digit it's missing."),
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
                .text("A full house needs a house that's almost finished, and early in a puzzle there usually isn't one. So turn the question around. Instead of asking what goes in a cell, pick a **digit** and ask where it can go."),
                .text("A house can't hold the same digit twice. So every copy of a digit already on the board keeps that digit out of the rest of its row, its column, and its box."),
                .diagram(blocks, caption: "This 5 rules out every other cell in its row, its column, and its box (gray). None of them can be a 5."),

                .heading("Sweeping into a box"),
                .text("Now find a box that doesn't have a 5 yet. It needs one somewhere. Look at the 5s in the boxes beside it, in the same rows and columns."),
                .diagram(question, caption: "The yellow box needs a 5. Two of its cells already hold other digits."),
                .text("Each of those 5s rules out a whole row or column of the box. Cross off those cells, and the cells that already have a digit. See how many are left."),
                .diagram(first, caption: "The 5 on the right rules out the top row of the box, the 5 in the middle the bottom row, and the 5 below the middle column. One cell is left."),
                .diagram(first.answered(), caption: "The box needs a 5, and this is the only cell that can take it."),

                .heading("Why it's called hidden"),
                .text("Look at that cell on its own and several digits might still seem possible. The answer doesn't come from the cell, it comes from the box: the box needs a 5, and there's only one place left to put it. That's why it's a **hidden** single."),

                .heading("Another one"),
                .text("Cells that already hold a digit do some of the work. Here the bottom right box needs a 9."),
                .diagram(second, caption: "Two rows and one column are ruled out by 9s nearby, and two cells are taken. That leaves the corner."),
                .diagram(second.answered(), caption: "The 9 goes in the corner."),
                .tip("Pick a digit that's already on the board several times. For each box that doesn't have it, follow its copies along the rows and columns into the box, and see whether only one cell is left."),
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
                .text("A hidden single follows one digit around the board. A **naked single** goes the other way: pick one empty cell and work out which digits it could still hold."),
                .text("The cell belongs to a row, a column, and a box. Any digit that's already in one of those three houses can't go in the cell. Gather them all up."),
                .diagram(single, caption: "The arrows bring in every digit from the cell's row, column, and box."),
                .checklist(present: Set(1...9).subtracting([7]), caption: "Between them, they have every digit except 7."),
                .diagram(solved, caption: "Nothing else fits, so the cell is a 7."),

                .heading("Count the different digits"),
                .text("It doesn't matter which house a digit comes from. A 3 in the row and a 3 in the box rule out the same thing, so repeats don't count twice. What matters is whether the three houses together show eight different digits."),
                .diagram(plain, caption: "Here's the same cell without the arrows. Try counting the digits it can see."),

                .heading("With notes"),
                .text("Later on you'll write small **notes** in the empty cells: the digits each cell could still be. With notes in, a naked single is easy to spot. It's a cell with just one note left."),
                .diagram(notes, caption: "Notes in the top middle box. The green cell has only one note, 1, so that's its digit."),

                .heading("Where to look"),
                .text("The best cells to try are where a crowded row, a crowded column, and a crowded box meet. A cell in an empty part of the board almost never has just one digit left."),
                .tip("Pick an empty cell where busy houses cross. Check off every digit in its row, column, and box. If only one digit from 1 to 9 is left, it goes in."),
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
                .text("A hidden single in a box asks where a digit can go inside one box. You can ask the same thing about a row or a column."),
                .text("Pick a row that's missing a digit, say 6. Each empty cell in the row also sits in a column and a box. If that column or box already has a 6, the cell can't be the 6."),
                .diagram(question, caption: "This row needs a 6. Where can it go?"),
                .diagram(row, caption: "Three 6s rule out one cell each, through their columns. The 6 at the top right rules out both empty cells in its box."),
                .diagram(row.answered(), caption: "One cell is left in the row, so the 6 goes there."),

                .heading("Columns too"),
                .text("A column works the same way, turned on its side. This column needs a 3."),
                .diagram(column, caption: "The 3s in the top and middle boxes each rule out two cells. The 3 to the right rules out one more."),
                .diagram(column.answered(), caption: "The 3 goes in the only cell left."),

                .heading("Why lines are harder"),
                .text("The cells of a box sit close together, so the digits that rule them out are right beside it. A row stretches across three boxes, so the blockers are spread out over much of the board. Take it one cell at a time: for each empty cell, look up and down its column and around its box."),
                .tip("Choose a row or column with only a few empty cells. For each digit it's missing, check each empty cell's column (or row) and box. If only one cell can take the digit, that's where it goes."),
            ]

        case .pairSingleBox:
            let pairOnly = D.pairSingle(D.box(1), digit: 5, pair: [D.cell(1, 0), D.cell(1, 1)],
                                        filled: [D.cell(1, 2), D.cell(2, 0), D.cell(2, 1), D.cell(2, 2), D.cell(2, 4), D.cell(2, 5)])
            var marks = pairOnly
            marks.questions = []
            marks.tints = [:]
            marks.tint(D.box(0), .house2)
            marks.arrows = marks.arrows.filter { D.boxOf($0.to) == 0 }
            marks.crossed = marks.crossed.filter { D.boxOf($0) == 0 }
            var question = D.pairSingle(D.box(1), digit: 5, pair: [D.cell(1, 0), D.cell(1, 1)],
                                        filled: [D.cell(1, 2), D.cell(2, 0), D.cell(2, 1), D.cell(2, 2), D.cell(2, 4), D.cell(2, 5)],
                                        arrows: false)
            question.tints = [:]
            question.tint(D.box(1), .house)
            question.tint(D.box(0), .house2)
            let column = D.pairSingle(D.box(4), digit: 8, pair: [D.cell(0, 5), D.cell(1, 5)],
                                      filled: [D.cell(0, 3), D.cell(0, 4), D.cell(1, 3), D.cell(1, 4), D.cell(4, 4), D.cell(5, 4)])
            return [
                .heading("When a box has two spots left"),
                .text("Sweep a digit into a box the way you did for hidden singles, and sometimes two cells are left instead of one. You can't place the digit yet. But you've learned something, so write it down: put the digit as a small note in both cells. That's a **pair**."),
                .diagram(marks, caption: "The 5 on the right rules out the top row of the blue box, and the bottom row is full. The box's 5 is in one of the two noted cells."),
                .text("Noting a digit only when it has two spots in a box is called the **Snyder method**, after Thomas Snyder, a world sudoku champion. You write far fewer notes than when you fill in every candidate, and each one tells you something useful."),

                .heading("A pair on one line"),
                .text("Look at where the pair sits. Both cells are in the middle row. Whichever one turns out to be the 5, the box's 5 is in that row. A row holds each digit once, so **the rest of the row can't have a 5**."),
                .text("So a pair on one row or column works almost like a placed digit: it blocks its line in the other two boxes it passes through."),
                .diagram(question, caption: "The yellow box needs a 5. The pair in the blue box sits on its middle row."),
                .diagram(pairOnly, caption: "The 5 on the right rules out the top row, the pair rules out the middle row, and two cells are full. One cell is left."),
                .diagram(pairOnly.answered(), caption: "The 5 goes in the only cell left. That's a **Pair Single**."),

                .heading("Columns work too"),
                .text("A pair that lines up in a column blocks that column in the boxes above and below."),
                .diagram(column, caption: "The top box's 8 is in its right column, so the middle box's right column can't have an 8. Other 8s and full cells rule out the rest."),
                .diagram(column.answered(), caption: "The 8 goes in the last cell."),

                .heading("Two digits on two cells"),
                .text("Sometimes two different digits are both noted on the same two cells of a box, say a 3-and-7 pair in both. Those two cells will hold the 3 and the 7, so no other digit can go there. Cross them off when you sweep a third digit into the box."),

                .heading("When pairs run out"),
                .text("On easier puzzles, pairs and singles are all you need. On harder ones there comes a point where no pair helps. Then it's time to note every digit that fits in every cell, and look for the moves that need full notes. Snowdoku's hints work this way, and say when that point comes."),
                // Solving method is hidden in Settings for now; put this back with it.
                // .text("If you'd rather note every digit from the start, choose Full notes under Solving method in Settings → Entry."),
                .tip("When a digit has only two spots in a box, note it in both. If they sit on one row or column, that line is blocked in the other boxes. Sweep the next box with that in mind."),
            ]

        case .pairSingleLine:
            let row = D.pairSingle(D.row(1), digit: 9, pair: [D.cell(7, 8), D.cell(8, 8)],
                                   filled: [D.cell(1, 0), D.cell(1, 2), D.cell(1, 3), D.cell(1, 4), D.cell(1, 6), D.cell(1, 7),
                                            D.cell(6, 6), D.cell(6, 7), D.cell(7, 6), D.cell(7, 7), D.cell(8, 6)])
            return [
                .heading("Pairs and lines"),
                .text("A pair blocks cells of rows and columns as well as boxes. When you look for a hidden single in a row, a pair in a column that crosses the row rules out the cell where they meet, as long as that cell is outside the pair's box."),
                .diagram(row, caption: "The second row needs a 9. In the bottom right box the 9 has two spots, both in the right column, so the row's last cell can't be the 9. The 9 in the top left box rules out one more cell."),
                .diagram(row.answered(), caption: "One cell is left in the row, so the 9 goes there."),
                .tip("When you check a row or column for a digit, look at the pairs in the boxes above, below or beside it, not only the digits placed."),
            ]

        default:
            return nil
        }
    }
}
