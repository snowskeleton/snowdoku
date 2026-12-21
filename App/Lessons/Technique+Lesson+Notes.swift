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
                .text("Singles only get you so far. In harder puzzles you'll reach a point where no cell is forced and no digit has just one spot. From here on, you'll need **notes**: small digits in each empty cell listing everything it could still be."),
                .text("A cell's notes are the digits that aren't in its row, its column, or its box yet. You can write them yourself or tap **Fill** to fill them all in. Each time you place a digit, it rules that digit out of the notes in its row, column, and box."),
                .diagram(intro, caption: "Notes in the top left box. Each empty cell lists the digits its row, column, and box don't have yet."),
                .text("Most of the moves from now on don't place a digit. They **remove notes**. Each one you remove brings a cell closer to having just one note left, and that's a naked single."),
                .text("From here on, the pictures number the rows and columns so the text can name a cell: **r2c5** means row 2, column 5, the same way hints name cells. To keep things clear, the pictures only show the notes that matter."),

                .heading("Where a box keeps its digit"),
                .text("Look at one digit inside one box. Sometimes all of its notes in that box sit in a single row."),
                .diagram(row, caption: "Only the 5s are shown. In the yellow box, the 5 can only go in row 2."),
                .text("The box needs a 5 somewhere, and wherever it goes, it'll be in row 2. That 5 is row 2's 5 as well, and a row only gets one. So none of the other cells in row 2, outside the box, can be a 5."),
                .diagram(rowMove, caption: "The box points along row 2 and removes the 5s from r2c5 and r2c8."),
                .diagram(rowMove.applied(), caption: "Two notes gone, and the other 5s on the board aren't affected."),
                .text("This is called **pointing**: the box's notes point along a line and clear it."),

                .heading("Columns too"),
                .text("It works the same when the notes line up in a column."),
                .diagram(col, caption: "In the bottom right box, the 8 can only go in column 8."),
                .diagram(colMove, caption: "So the 8s in column 8 above the box can go."),
                .tip("In a box, look for a digit whose notes sit in two or three cells of the same row or column. Then follow that line out of the box and remove the digit from it."),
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
                .text("Pointing starts from a box and looks out along a line. **Claiming** starts from a line and looks into a box."),
                .text("Take a row and one digit it still needs. If every note for that digit in the row falls inside a single box, the row's copy will be in that box."),
                .diagram(row, caption: "Only the 7s are shown. Row 4 can only put its 7 in r4c1 or r4c3, both in the left box."),
                .text("Wherever the row's 7 goes, it's also the box's 7, and the box only gets one. So the box's other cells, the ones off row 4 (blue), can't be 7. The row claims the digit for its part of the box."),
                .diagram(rowMove, caption: "The 7s in the rest of the box go."),
                .diagram(rowMove.applied(), caption: "The box's 7 is now limited to row 4, the same as the row's."),

                .heading("With a column"),
                .diagram(col, caption: "Column 6 can only put its 3 in r1c6 or r3c6, inside the top middle box."),
                .diagram(colMove, caption: "So the box's other 3s, off column 6, go."),

                .heading("Pointing or claiming?"),
                .text("Both come from the same fact: a digit's notes sit only where a box and a line cross. If it's the box that has nowhere else, it's pointing, and you clear the line. If it's the line that has nowhere else, it's claiming, and you clear the box. You don't need to remember which is which, only to check both."),
                .tip("For each row and column, check whether a digit's notes are all bunched into one of its three boxes. If they are, remove that digit from the rest of the box."),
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
                .text("Find two cells in the same house that have exactly the same two notes, and no others. Say both have just 3 and 7."),
                .diagram(row, caption: "Row 3. The yellow notes: r3c2 and r3c6 can each only be 3 or 7."),
                .text("One of the two cells will be 3 and the other 7. You don't know which way round yet, but it doesn't matter: either way, both of the row's 3 and 7 are used up by those two cells. No other cell in the row can have them."),
                .diagram(rowMove, caption: "Remove 3 and 7 from every other cell in the row."),
                .diagram(rowMove.applied(), caption: "r3c8 is left with only one note, 2, so it's a naked single."),
                .text("That's a **naked pair**: naked because the two digits are right there in the notes, with nothing else to hide them."),

                .heading("In a box"),
                .text("Any house works. Here two cells of a box have just 1 and 9."),
                .diagram(box, caption: "The middle box: r4c4 and r6c6 are both 1 or 9."),
                .diagram(boxMove, caption: "So 1 and 9 go from the box's other cells."),
                .tip("Look for two cells in the same row, column, or box with the same two notes, and nothing else. Clear those two digits from the rest of the house."),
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
                .text("When the two cells of a naked pair sit in the same box **and** the same row or column, the pair is locked into both houses at once. Clear the two digits from the rest of the box and from the rest of the line."),
                .diagram(locked, caption: "r1c1 and r1c2 both have just 2 and 6. They share row 1 (yellow) and the top left box (blue)."),
                .diagram(lockedMove, caption: "Every other 2 and 6 in the row and in the box goes."),
                .diagram(lockedMove.applied(), caption: "Four cells left with a single note each."),
                .text("Locked pairs are the easiest pairs to spot, because the two cells sit side by side, often right next to each other."),
                .tip("Inside each box, look for two cells in the same row or column with matching two-note pairs."),
            ]

        case .hiddenPair:
            var row = D.board(rows: 7...7)
            row.given("r7c2=3 r7c6=6 r7c9=7")
            row.note("r7c1=1249 r7c3=124 r7c4=12589 r7c5=249 r7c7=1458 r7c8=129")
            row.mark("r7c4=58 r7c7=58", .key)
            var move = row
            move.remove("r7c4=129 r7c7=14")

            // Without notes: row 9's 4 and 5 share r9c4 and r9c7, one in box 8 and one in box 9.
            // Each step shows only the copies of the digit it scans, so no arrow runs through another digit.
            var row9 = D.board(rows: 2...9)
            row9.given("r9c1=7 r9c6=6 r9c8=9")
            row9.tint(D.house("r9"), .house)
            var scan = row9
            scan.given("r2c9=4 r3c5=5 r3c9=2 r5c5=4 r5c9=5 r7c1=5 r7c3=4 r8c1=2")
            var fours = row9
            fours.given("r2c9=4 r5c5=4 r7c3=4")
            fours.tint(D.cells("r9c2 r9c3 r9c5 r9c9"), .ruledOut)
            fours.arrow("r7c3", "r9c2"); fours.arrow("r7c3", "r9c3")
            fours.arrow("r5c5", "r9c5"); fours.arrow("r2c9", "r9c9")
            fours.mark("r9c4=4 r9c7=4", .key)
            var fives = row9
            fives.given("r3c5=5 r5c9=5 r7c1=5")
            fives.tint(D.cells("r9c2 r9c3 r9c5 r9c9"), .ruledOut)
            fives.arrow("r7c1", "r9c2"); fives.arrow("r7c1", "r9c3")
            fives.arrow("r3c5", "r9c5"); fives.arrow("r5c9", "r9c9")
            fives.mark("r9c4=45 r9c7=45", .key)
            var two = row9
            two.given("r3c9=2 r8c1=2")
            two.mark("r9c4=45 r9c7=45", .other)
            two.tint(D.cells("r9c2 r9c3 r9c9"), .ruledOut)
            two.arrow("r8c1", "r9c2"); two.arrow("r8c1", "r9c3"); two.arrow("r3c9", "r9c9")
            two.solved("r9c5=2")
            return [
                .heading("Hidden among other notes"),
                .text("A naked pair is easy to see because the two cells hold only the two digits. A **hidden pair** is the same thing in disguise: two digits that can only go in the same two cells of a house, even though those cells have other notes too."),
                .diagram(row, caption: "Row 7 is missing 1, 2, 4, 5, 8, and 9. Where can the 5 go? And the 8?"),
                .text("Count where each digit can go. The 5 has only two spots, r7c4 and r7c7. So does the 8, in the very same two cells. The row needs both digits, and they have only those two cells to share, so those cells must be 5 and 8."),
                .text("That leaves no room for anything else in them. Their other notes can go."),
                .diagram(move, caption: "r7c4 and r7c7 lose every note except 5 and 8."),
                .diagram(move.applied(), caption: "Now the pair is naked: two cells with just 5 and 8."),

                .heading("Naked and hidden go together"),
                .text("In a house with several empty cells, a hidden pair and a naked group always come together. Here, once 5 and 8 own their two cells, the other four empty cells hold the other four digits. Sometimes the naked group is easier to see, sometimes the hidden pair. Look for whichever is smaller."),
                .tip("In a house, go through the missing digits and count the cells each one can use. Two digits with exactly the same two cells are a hidden pair."),

                .heading("Finding one without notes"),
                .text("You don't need full notes to find a hidden pair. Pick a row or column that's missing a few digits, and cross off the cells each digit can't use."),
                .diagram(scan, caption: "Row 9 needs a 4 and a 5. Where can they go?"),
                .text("Start with the 4. Box 7 already has one, which rules out r9c2 and r9c3. Column 5 has one, so not r9c5, and column 9 has one, so not r9c9. That leaves the 4 with two cells."),
                .diagram(fours, caption: "The 4 can only go in r9c4 or r9c7."),
                .text("Now do the same with the 5. The 5s in box 7, column 5 and column 9 rule out the same cells, so the 5 has the same two spots."),
                .diagram(fives, caption: "4 and 5 share r9c4 and r9c7. Write both digits in both cells."),
                .text("This pair is hard to spot because its two cells sit in different boxes. Notes you make box by box never stack it in one cell, so you have to scan the row."),
                .text("Nothing else fits in those two cells now, so check what else row 9 needs. The 2s in box 7 and column 9 rule out three more cells, which leaves r9c5 for the 2."),
                .diagram(two, caption: "r9c5 is the 2."),
                .tip("After you place a digit, check its row and column. A row with a few cells left often hides a pair across two boxes."),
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
                .text("A naked pair is two cells with two digits between them. Add one more cell and one more digit and you have a **naked triple**: three cells in a house whose notes, all together, are just three digits."),
                .diagram(row, caption: "Row 5. The yellow notes: r5c1 has 1 and 2, r5c4 has 2 and 6, r5c9 has 1 and 6."),
                .text("Not every cell needs all three digits. Here no cell has more than two, but between them the three cells only use 1, 2, and 6. Three cells, three digits: they'll take all three, one each."),
                .diagram(move, caption: "So 1, 2, and 6 go from the rest of the row."),
                .diagram(move.applied(), caption: "The other three cells now share 5, 7, and 8."),
                .tip("Look for three cells in a house with two or three notes each, all drawn from the same three digits."),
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
                .text("A **hidden triple** is a hidden pair with one more digit: three digits that, in a house, can only go in the same three cells."),
                .diagram(row, caption: "Row 1. The 3 can go in r1c2 or r1c8, the 4 in r1c2 or r1c5, the 9 in r1c5 or r1c8."),
                .text("None of the three digits can go anywhere else in the row, and they only have three cells between them. So those three cells hold 3, 4, and 9, and their other notes can go."),
                .diagram(move, caption: "The three cells keep only 3, 4, and 9."),
                .diagram(move.applied(), caption: "And the other three cells are a naked triple: 5, 6, and 8."),
                .text("You can find one without full notes too, the same way as a hidden pair: in a row or column, cross off the cells each missing digit can't use, and look for three digits left with the same three cells."),
                .tip("In a house, list where each missing digit can go. If three digits only ever show up in the same three cells, you've found it."),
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
                .text("Where a box meets a row, three cells line up. When all three are empty and their notes use only three digits, those three digits are locked into both the box and the row. It's the triple version of a locked pair."),
                .diagram(locked, caption: "r1c1, r1c2, and r1c3 only use 2, 5, and 8."),
                .diagram(move, caption: "Remove 2, 5, and 8 from the rest of row 1 and the rest of the box."),
                .tip("Look for a box segment with all three cells open and only three different digits among their notes."),
            ]

        default:
            return nil
        }
    }
}
