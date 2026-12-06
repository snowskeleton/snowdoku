import SudokuCore

/// Part 2 of the campaign: notes, intersections and subsets.
extension Technique {
    var notesLesson: [LessonBlock]? {
        typealias D = LessonDiagram
        switch self {
        case .pointing:
            var intro = D()
            intro.scatter(30, seed: 11)
            intro.tint(D.box(0), .house)
            intro.fillNotes(D.box(0))

            var row = D.board()
            row.tint(D.house("b1"), .house)
            row.mark("r2c1=5 r2c3=5", .key)
            row.cands(5, "r2c5 r2c8 r1c5 r5c2 r7c3 r3c7 r8c8 r6c6")
            var rowMove = row
            rowMove.remove("r2c5=5 r2c8=5")
            rowMove.arrow("r2c3", "r2c8")

            var col = D.board()
            col.tint(D.house("b9"), .house)
            col.mark("r7c8=8 r9c8=8", .key)
            col.cands(8, "r2c8 r4c8 r8c2 r5c5 r1c3 r8c4")
            var colMove = col
            colMove.remove("r2c8=8 r4c8=8")
            colMove.arrow("r7c8", "r2c8")
            return [
                .heading("Writing notes"),
                .text("Harder puzzles get stuck: no cell or spot has just one choice. Now you need **notes**, small digits that show what a cell could be."),
                .text("A cell's notes are the digits its row, column and box don't have yet. Write them, or tap **Fill**. Placing a digit removes it from notes around it."),
                .diagram(intro, caption: "Each cell lists the digits its row, column and box don't have."),
                .text("Most moves from here **remove notes**. When a cell is down to one note, that's a naked single."),
                .text("The pictures number rows and columns. **r2c5** means row 2, column 5. They show only the notes that matter."),

                .heading("Where a box keeps its digit"),
                .text("Pick a digit in a box. Sometimes all its notes there sit in one row."),
                .diagram(row, caption: "Only 5s are shown. In the yellow box, the 5 must be in row 2."),
                .text("Wherever the box's 5 goes, it's in row 2. A row gets one 5. So the rest of row 2 can't be 5."),
                .diagram(rowMove, caption: "Remove the 5s from r2c5 and r2c8."),
                .diagram(rowMove.applied(), caption: "Two notes gone. Other 5s stay."),
                .text("This is **pointing**: the box points along the row and clears it."),

                .heading("Columns too"),
                .text("Same thing in a column."),
                .diagram(col, caption: "In the bottom right box, the 8 must be in column 8."),
                .diagram(colMove, caption: "So the 8s above it in column 8 go."),
                .tip("In a box, find a digit whose notes sit in one row or column. Remove it from the rest of that line."),
            ]

        case .claiming:
            var row = D.board()
            row.tint(D.house("r4"), .house)
            row.tint(D.cells("r5c1 r5c2 r5c3 r6c1 r6c2 r6c3"), .house2)
            row.mark("r4c1=7 r4c3=7", .key)
            row.cands(7, "r5c2 r6c1 r6c3 r8c2 r1c3 r9c7 r2c5")
            var rowMove = row
            rowMove.remove("r5c2=7 r6c1=7 r6c3=7")

            var col = D.board()
            col.tint(D.house("c6"), .house)
            col.tint(D.cells("r1c4 r1c5 r2c4 r2c5 r3c4 r3c5"), .house2)
            col.mark("r1c6=3 r3c6=3", .key)
            col.cands(3, "r2c4 r1c5 r7c2 r5c8 r9c4")
            var colMove = col
            colMove.remove("r2c4=3 r1c5=3")
            return [
                .heading("The other way round"),
                .text("Pointing goes from a box out to a line. **Claiming** goes from a line into a box."),
                .text("Pick a row and a digit. If all its notes in the row sit in one box, the row's copy is in that box."),
                .diagram(row, caption: "Only 7s are shown. Row 4's 7 must be in r4c1 or r4c3, both in the left box."),
                .text("That 7 is also the box's 7. So the rest of the box, off row 4 (blue), can't be 7."),
                .diagram(rowMove, caption: "The other 7s in the box go."),
                .diagram(rowMove.applied(), caption: "Now the box's 7 must be in row 4 too."),

                .heading("With a column"),
                .diagram(col, caption: "Column 6's 3 must be in r1c6 or r3c6, in the top middle box."),
                .diagram(colMove, caption: "So the box's other 3s go."),

                .heading("Pointing or claiming?"),
                .text("Both work where a box and a line cross. If the box has nowhere else, clear the line. If the line has nowhere else, clear the box. Just check both."),
                .tip("In each row and column, see if a digit's notes all sit in one box. If so, clear it from the rest of that box."),
            ]

        case .nakedPair:
            var row = D.board(rows: 3...3)
            row.given("r3c3=5 r3c7=6 r3c9=9")
            row.note("r3c1=134 r3c4=1378 r3c5=148 r3c8=27")
            row.mark("r3c2=37 r3c6=37", .key)
            var rowMove = row
            rowMove.remove("r3c1=3 r3c4=37 r3c8=7")

            var box = D.board(rows: 4...6, cols: 4...6)
            box.given("r4c6=3 r5c5=5 r6c4=7 r6c5=6")
            box.note("r4c5=124 r5c4=489 r5c6=1248")
            box.mark("r4c4=19 r6c6=19", .key)
            var boxMove = box
            boxMove.remove("r4c5=1 r5c4=9 r5c6=1")
            return [
                .heading("Two cells, two digits"),
                .text("Find two cells in a row, column or box with the same two notes and nothing else. Say 3 and 7."),
                .diagram(row, caption: "Row 3: r3c2 and r3c6 can only be 3 or 7."),
                .text("One is 3 and one is 7. You don't know which, but the row's 3 and 7 are both taken. No other cell in the row can have them."),
                .diagram(rowMove, caption: "Remove 3 and 7 from the rest of the row."),
                .diagram(rowMove.applied(), caption: "r3c8 has one note left, 2. That's a naked single."),
                .text("That's a **naked pair**. The two digits are right there in the notes."),

                .heading("In a box"),
                .text("It works in a box too. Two cells here have just 1 and 9."),
                .diagram(box, caption: "r4c4 and r6c6 are both 1 or 9."),
                .diagram(boxMove, caption: "So 1 and 9 go from the rest of the box."),
                .tip("Find two cells in a row, column or box with the same two notes. Clear those digits from the rest."),
            ]

        case .lockedPair:
            var locked = D.board(rows: 1...3)
            locked.tint(D.house("b1"), .house2)
            locked.tint(D.house("r1"), .house)
            locked.mark("r1c1=26 r1c2=26", .key)
            locked.note("r1c5=268 r1c8=69 r2c3=246 r3c2=16")
            var lockedMove = locked
            lockedMove.remove("r1c5=26 r1c8=6 r2c3=26 r3c2=6")
            return [
                .heading("A pair that pays twice"),
                .text("If a naked pair shares a box **and** a row or column, clear the two digits from both."),
                .diagram(locked, caption: "r1c1 and r1c2 are both 2 or 6. They share row 1 (yellow) and the box (blue)."),
                .diagram(lockedMove, caption: "Every other 2 and 6 in the row and box goes."),
                .diagram(lockedMove.applied(), caption: "Four cells are left with one note each."),
                .text("These are easy to spot. The two cells are often side by side."),
                .tip("In each box, look for two cells in one row or column with the same two notes."),
            ]

        case .hiddenPair:
            var row = D.board(rows: 7...7)
            row.given("r7c2=3 r7c6=6 r7c9=7")
            row.note("r7c1=1249 r7c3=124 r7c4=12589 r7c5=249 r7c7=1458 r7c8=129")
            row.mark("r7c4=58 r7c7=58", .key)
            var move = row
            move.remove("r7c4=129 r7c7=14")
            return [
                .heading("Hidden among other notes"),
                .text("A **hidden pair** is two digits that fit only in the same two cells. The cells may have other notes too."),
                .diagram(row, caption: "Row 7 needs 1, 2, 4, 5, 8 and 9. Where can the 5 go? The 8?"),
                .text("The 5 fits only in r7c4 and r7c7. So does the 8. So those two cells are 5 and 8."),
                .text("Their other notes can go."),
                .diagram(move, caption: "r7c4 and r7c7 keep only 5 and 8."),
                .diagram(move.applied(), caption: "Now it's a naked pair."),

                .heading("Naked and hidden go together"),
                .text("A hidden pair always comes with a naked group. Once 5 and 8 own their cells, the other four cells hold the other four digits. Look for whichever is smaller."),
                .tip("For each missing digit, count the cells it fits. Two digits with the same two cells are a hidden pair."),
            ]

        case .nakedTriple:
            var row = D.board(rows: 5...5)
            row.given("r5c2=4 r5c5=9 r5c8=3")
            row.note("r5c3=1257 r5c6=5678 r5c7=2578")
            row.mark("r5c1=12 r5c4=26 r5c9=16", .key)
            var move = row
            move.remove("r5c3=12 r5c6=6 r5c7=2")
            return [
                .heading("Three cells, three digits"),
                .text("A **naked triple** is three cells whose notes, all together, are just three digits."),
                .diagram(row, caption: "Row 5: r5c1 has 1 and 2, r5c4 has 2 and 6, r5c9 has 1 and 6."),
                .text("A cell doesn't need all three. Together these three cells use only 1, 2 and 6, so they take all three."),
                .diagram(move, caption: "So 1, 2 and 6 go from the rest of the row."),
                .diagram(move.applied(), caption: "The other three cells now share 5, 7 and 8."),
                .tip("Find three cells with notes from the same three digits."),
            ]

        case .hiddenTriple:
            var row = D.board(rows: 1...1)
            row.given("r1c1=7 r1c4=1 r1c9=2")
            row.note("r1c2=3456 r1c5=4689 r1c8=359 r1c3=568 r1c6=568 r1c7=568")
            row.mark("r1c2=34 r1c5=49 r1c8=39", .key)
            var move = row
            move.remove("r1c2=56 r1c5=68 r1c8=5")
            return [
                .heading("Three digits, three cells"),
                .text("A **hidden triple** is three digits that fit only in the same three cells."),
                .diagram(row, caption: "Row 1: the 3 fits r1c2 or r1c8, the 4 fits r1c2 or r1c5, the 9 fits r1c5 or r1c8."),
                .text("These three digits fit only in three cells. So those cells are 3, 4 and 9, and their other notes go."),
                .diagram(move, caption: "The three cells keep only 3, 4 and 9."),
                .diagram(move.applied(), caption: "The other three cells are a naked triple: 5, 6 and 8."),
                .tip("For each missing digit, list where it fits. Three digits that share the same three cells are a hidden triple."),
            ]

        case .lockedTriple:
            var locked = D.board(rows: 1...3)
            locked.tint(D.house("b1"), .house2)
            locked.tint(D.house("r1"), .house)
            locked.mark("r1c1=25 r1c2=258 r1c3=58", .key)
            locked.note("r1c6=27 r1c8=59 r2c2=24 r3c3=689")
            var move = locked
            move.remove("r1c6=2 r1c8=5 r2c2=2 r3c3=8")
            return [
                .heading("A full segment"),
                .text("Where a box meets a row, three cells line up. If all three are empty and use just three digits, those digits leave the rest of the box and the row."),
                .diagram(locked, caption: "r1c1, r1c2 and r1c3 use only 2, 5 and 8."),
                .diagram(move, caption: "Remove 2, 5 and 8 from the rest of row 1 and the box."),
                .tip("Find three empty cells in a line inside a box, with only three digits between them."),
            ]

        default:
            return nil
        }
    }
}
