import SudokuCore

/// Part 3 of the campaign: single-digit patterns, finned X-Wings, unique rectangles and quads.
extension Technique {
    var patternsLesson: [LessonBlock]? {
        typealias D = LessonDiagram
        switch self {
        case .xWing:
            var wing = D.board()
            wing.tint(D.house("r2"), .house)
            wing.tint(D.house("r7"), .house)
            wing.mark("r2c3=4 r2c8=4 r7c3=4 r7c8=4", .key)
            wing.cands(4, "r4c3 r9c3 r5c8 r4c5 r5c1 r9c6 r1c5 r1c6 r8c9")
            var caseA = D.board()
            caseA.tint(D.house("r2"), .house)
            caseA.tint(D.house("r7"), .house)
            caseA.mark("r2c3=4 r7c8=4", .a)
            caseA.cands(4, "r2c8 r7c3")
            var caseB = caseA
            caseB.marks = [:]
            caseB.mark("r2c8=4 r7c3=4", .b)
            var move = wing
            move.tints = [:]
            move.tint(D.house("c3"), .house2)
            move.tint(D.house("c8"), .house2)
            move.remove("r4c3=4 r9c3=4 r5c8=4")
            return [
                .heading("Follow one digit across the board"),
                .text("Many techniques from here are about one digit. Look at one digit at a time and ignore the other notes, like these pictures do."),
                .text("Find two rows where a digit has just two spots each. If the spots are in the same two columns, the four cells form a rectangle. That's an **X-Wing**."),
                .diagram(wing, caption: "Only 4s are shown. Rows 2 and 7 each have the 4 in two cells, both in columns 3 and 8."),

                .heading("Two ways it can go"),
                .text("Row 2's 4 goes in column 3 or column 8. Try both."),
                .diagram(caseA, caption: "If row 2's 4 is in column 3, row 7's must be in column 8."),
                .diagram(caseB, caption: "If row 2's 4 is in column 8, row 7's is in column 3."),
                .text("Either way, the two rows put one 4 in each column. A column gets one 4, so the rest of both columns can't have it."),
                .diagram(move, caption: "Remove the 4 from columns 3 and 8, outside rows 2 and 7."),
                .diagram(move.applied(), caption: "Other 4s stay."),

                .heading("Rows or columns"),
                .text("It works with rows and columns swapped. Two columns, same two rows: clear the digit from the rest of those rows."),
                .tip("Pick a digit and find rows where it has two spots. If two rows line up, clear the digit from those columns. Then try columns."),
            ]

        case .skyscraper:
            var sky = D.board()
            sky.tint(D.house("c2"), .house)
            sky.tint(D.house("c6"), .house)
            sky.mark("r1c2=6 r8c2=6 r3c6=6 r8c6=6", .key)
            sky.cands(6, "r1c5 r3c3 r5c4 r6c9 r9c8 r2c8")
            var linked = sky
            linked.chain("r1c2=6", "r8c2=6", "r8c6=6", "r3c6=6")
            var move = linked
            move.tints = [:]
            move.tint(D.cells("r1c4 r1c5 r1c6 r3c1 r3c2 r3c3"), .ruledOut)
            move.tint(D.cells("r1c2 r3c6"), .pattern)
            move.remove("r1c5=6 r3c3=6")
            return [
                .heading("Strong links"),
                .text("When a digit has just two spots in a row, column or box, one of them is it. That's a **strong link**."),
                .text("A **skyscraper** is two strong links on one digit, in two columns (or rows), with one end of each in the same row."),
                .diagram(sky, caption: "Only 6s are shown. Columns 2 and 6 each have the 6 in two cells. Both bottom ends are in row 8."),

                .heading("The base and the tops"),
                .text("Think of two towers. Their bottoms share row 8, so at most one bottom is a 6."),
                .text("If a bottom isn't the 6, its top is. One bottom must miss, so **at least one top is a 6**."),
                .diagram(linked, caption: "Solid lines: one end must be the 6. Dashed line: they can't both be the 6."),
                .text("A cell that sees both tops can't be a 6."),
                .diagram(move, caption: "The gray cells see both tops, r1c2 and r3c6. The 6s in r1c5 and r3c3 go."),
                .tip("For one digit, find two columns (or rows) with two spots each, one end lined up. Clear the digit from cells that see both loose ends."),
            ]

        case .twoStringKite:
            var kite = D.board()
            kite.tint(D.house("r1"), .house)
            kite.tint(D.house("c3"), .house2)
            kite.mark("r1c2=2 r1c8=2 r2c3=2 r7c3=2", .key)
            kite.cands(2, "r3c1 r7c8 r5c5 r9c9 r4c7")
            var linked = kite
            linked.chain("r1c8=2", "r1c2=2", "r2c3=2", "r7c3=2")
            var move = linked
            move.tints = [:]
            move.tint(D.cells("r1c8 r7c3"), .pattern)
            move.tint(D.cells("r7c8"), .ruledOut)
            move.remove("r7c8=2")
            move.arrow("r1c8", "r7c8")
            move.arrow("r7c3", "r7c8")
            return [
                .heading("A row and a column"),
                .text("A **2-string kite** is like a skyscraper, but one link is in a row and one in a column. One end of each sits in the same box."),
                .diagram(kite, caption: "Only 2s are shown. Row 1 has the 2 in r1c2 and r1c8. Column 3 has it in r2c3 and r7c3."),
                .text("r1c2 and r2c3 share a box, so they can't both be 2. Follow the other link, and **r1c8 or r7c3 is a 2**."),
                .diagram(linked, caption: "Strong, weak, strong."),
                .text("r7c8 sees both r1c8 and r7c3. Whichever is the 2, r7c8 can't be."),
                .diagram(move, caption: "The 2 goes from r7c8."),
                .tip("For one digit, find a row and a column with two spots each, meeting in a box. Check the cell where their far ends cross."),
            ]

        case .turbotFish:
            var fish = D.board()
            fish.tint(D.house("c1"), .house)
            fish.tint(D.house("b5"), .house2)
            fish.mark("r1c1=9 r4c1=9 r4c5=9 r6c6=9", .key)
            fish.cands(9, "r1c6 r8c3 r9c7 r2c8 r7c6")
            fish.chain("r1c1=9", "r4c1=9", "r4c5=9", "r6c6=9")
            var move = fish
            move.tints = [:]
            move.tint(D.cells("r1c1 r6c6"), .pattern)
            move.remove("r1c6=9")
            return [
                .heading("Strong, weak, strong"),
                .text("Skyscrapers and kites share one shape: strong link, **weak link** (two cells that can't both be the digit), strong link. That shape is a **turbot fish**."),
                .text("Links can be in boxes too. This one is neither a skyscraper nor a kite."),
                .diagram(fish, caption: "Only 9s. Column 1 and the middle box (blue) each have two 9s. r4c1 and r4c5 share row 4."),
                .text("If r1c1 isn't 9, r4c1 is. Then r4c5 isn't. Then r6c6 is. So **r1c1 or r6c6 is 9**."),
                .diagram(move, caption: "r1c6 sees r1c1 and r6c6, so it can't be 9."),
                .text("Look for a box with a digit in just two cells. It can link two lines that never meet."),
                .tip("For one digit, find two strong links whose ends see each other. Check cells that see both other ends."),
            ]

        case .finnedXWing:
            var fin = D.board()
            fin.tint(D.house("r2"), .house)
            fin.tint(D.house("r6"), .house)
            fin.tint(D.house("b6"), .fin)
            fin.mark("r2c2=3 r2c7=3 r6c2=3 r6c7=3", .key)
            fin.mark("r6c8=3", .fin)
            fin.cands(3, "r4c7 r9c7 r8c2 r5c4")
            var move = fin
            move.remove("r4c7=3")
            return [
                .heading("Almost an X-Wing"),
                .text("An X-Wing can be spoiled by an extra note. If that note, the **fin**, is in the same box as a corner, you can still use it a little."),
                .diagram(fin, caption: "Only 3s. Rows 2 and 6 would be an X-Wing on columns 2 and 7, but row 6 has an extra 3 in r6c8: the fin (purple)."),

                .heading("Either the fin, or the X-Wing"),
                .text("If the fin isn't the 3, the X-Wing works. If the fin is the 3, the rest of its box can't be."),
                .text("Clear a cell only if **both** rule it out: it's in an X-Wing column and in the fin's box."),
                .diagram(move, caption: "r4c7 is in column 7 and the fin's box, so it loses its 3. r9c7 and r8c2 keep theirs."),
                .tip("Find an almost X-Wing with extra notes in one box, by a corner. Only cells in that box can lose the digit."),
            ]

        case .sashimiXWing:
            var fish = D.board()
            fish.tint(D.house("r2"), .house)
            fish.tint(D.house("r6"), .house)
            fish.tint(D.house("b6"), .fin)
            fish.mark("r2c2=3 r2c7=3 r6c2=3", .key)
            fish.mark("r6c8=3 r6c9=3", .fin)
            fish.cands(3, "r4c7 r9c7 r8c2 r5c4")
            var move = fish
            move.remove("r4c7=3")
            return [
                .heading("A missing corner"),
                .text("A **sashimi** X-Wing is a finned X-Wing with a corner missing. The fin, in that corner's box, stands in for it."),
                .diagram(fish, caption: "Row 2 has the 3 in columns 2 and 7. Row 6 has it in column 2 and two cells in the right box, but not r6c7."),
                .text("Same idea. If no fin is the 3, row 6's 3 is in column 2, so row 2's is in column 7. If a fin is the 3, the right box has its 3. Either way, r4c7 can't be 3."),
                .diagram(move, caption: "Only cells in a pattern column and the fins' box can be cleared."),
                .tip("Find a row with the digit in one corner, plus a cell or two in the missing corner's box."),
            ]

        case .uniqueRectangle1:
            var deadly = D.board(rows: 1...3, cols: 1...6)
            deadly.given("r1c1=4 r1c4=7 r3c1=7 r3c4=4")
            deadly.tint("r1c1 r1c4 r3c1 r3c4", .pattern)
            var swapped = D.board(rows: 1...3, cols: 1...6)
            swapped.given("r1c1=7 r1c4=4 r3c1=4 r3c4=7")
            swapped.tint("r1c1 r1c4 r3c1 r3c4", .pattern)
            var ur = D.board(rows: 1...3)
            ur.mark("r1c1=47 r1c4=47 r3c1=47 r3c4=47", .key)
            ur.note("r3c4=9")
            ur.tint("r3c4", .target)
            var move = ur
            move.remove("r3c4=47")
            return [
                .heading("One solution only"),
                .text("A real sudoku has one answer. These techniques use that. (Only these do. On a puzzle with two answers, they could go wrong.)"),
                .text("Picture four cells at the corners of a rectangle: two rows, two columns and **just two boxes**. They hold 4 and 7, crosswise."),
                .diagram(deadly, caption: "Four corners, two rows, two columns, two boxes."),
                .text("Swap the 4s and 7s, and every row, column and box still works. That means two answers, so a real puzzle never ends up here. This is the **deadly pattern**."),
                .diagram(swapped, caption: "Swapped. Both work, so neither can be the only answer."),
                .text("Why two boxes? Across four boxes, a swap would break the boxes. In two boxes, each one loses a 4 and gains a 4."),

                .heading("Avoiding it"),
                .text("Say three corners have just 4 and 7, and the fourth has 4, 7 and more."),
                .diagram(ur, caption: "Three corners are 4 or 7. The fourth, r3c4, could be 4, 7 or 9."),
                .text("If r3c4 were 4 or 7, you'd get the deadly pattern. So r3c4 must be its extra digit."),
                .diagram(move, caption: "Remove 4 and 7 from the fourth corner."),
                .diagram(move.applied(), caption: "r3c4 is 9. This is a **unique rectangle**, type 1."),
                .tip("Find three corners of a rectangle with the same two notes, in two boxes. The fourth corner loses those digits."),
            ]

        case .uniqueRectangle2:
            var ur = D.board(rows: 1...3)
            ur.mark("r1c1=47 r1c4=47 r3c1=47 r3c4=47", .key)
            ur.mark("r3c1=1 r3c4=1", .other)
            ur.note("r3c7=16 r3c9=19")
            var move = ur
            move.tint("r3c2 r3c3 r3c5 r3c6 r3c7 r3c8 r3c9", .ruledOut)
            move.remove("r3c7=1 r3c9=1")
            return [
                .heading("The same extra digit twice"),
                .text("In type 2, two corners are just 4 and 7. The other two, side by side, both have the same extra digit."),
                .diagram(ur, caption: "The bottom corners, r3c1 and r3c4, are 4, 7 or 1."),
                .text("If neither bottom corner were 1, you'd get the deadly pattern. So one of them is 1."),
                .text("A cell that sees both can't be 1. Here they share row 3."),
                .diagram(move, caption: "The 1 goes from the rest of row 3."),
                .tip("Find a rectangle with two plain corners and two that add the same digit. Clear that digit from cells that see both."),
            ]

        case .uniqueRectangle5:
            var ur = D.board(rows: 1...3)
            ur.mark("r1c1=47 r1c4=47 r3c1=47 r3c4=47", .key)
            ur.mark("r1c4=9 r3c1=9", .other)
            ur.note("r1c3=69 r3c5=29")
            var move = ur
            move.tint("r1c2 r1c3 r3c5 r3c6", .ruledOut)
            move.remove("r1c3=9 r3c5=9")
            return [
                .heading("Extras across the diagonal"),
                .text("Type 5 is type 2 with the extras on opposite corners. (Or on three corners.)"),
                .diagram(ur, caption: "r1c4 and r3c1 both add a 9."),
                .text("One of them is 9. Opposite corners share no row, column or box, so look for cells that see **both**."),
                .diagram(move, caption: "r1c3 sees r1c4 (row) and r3c1 (box). r3c5 sees r3c1 (row) and r1c4 (box). Both lose the 9."),
                .tip("With extras on opposite corners, look in the two boxes for cells that share a row with one and a box with the other."),
            ]

        case .uniqueRectangle4:
            var ur = D.board(rows: 1...3)
            ur.mark("r1c1=47 r1c4=47", .key)
            ur.note("r3c1=247 r3c4=478 r3c7=289 r3c8=29")
            ur.mark("r3c1=4 r3c4=4", .other)
            ur.tint(D.house("r3"), .house)
            var move = ur
            move.remove("r3c1=7 r3c4=7")
            return [
                .heading("A digit with nowhere else"),
                .text("In type 4, the two corners with extras have different extras. But sometimes a rectangle digit is stuck in those two corners."),
                .diagram(ur, caption: "In row 3, the 4 fits only in r3c1 and r3c4."),
                .text("One of them is 4. If the other were 7, you'd get the deadly pattern. So neither can be 7."),
                .diagram(move, caption: "Remove 7 from both bottom corners."),
                .tip("If one rectangle digit has a strong link between the two extra corners, remove the other digit from both."),
            ]

        case .bugPlusOne:
            var row = D.board(rows: 4...4)
            row.given("r4c2=1 r4c4=3 r4c6=4 r4c7=6 r4c8=7 r4c9=9")
            row.note("r4c1=25 r4c3=58 r4c5=258")
            row.mark("r4c5=5", .key)
            row.tint("r4c5", .target)
            return [
                .heading("A grave to avoid"),
                .text("BUG means **Bivalue Universal Grave**: every empty cell has two notes, and each note shows up twice in each row, column and box. That board has two answers, so a real puzzle never gets there."),
                .text("Late in a hard puzzle, you may get close: every cell has two notes but one, which has three."),
                .heading("The odd one out"),
                .text("That cell keeps the grave away. In its row, two of its digits show up twice. The third shows up three times. That third digit goes in."),
                .diagram(row, caption: "Row 4, nearly done. The 2 shows up twice, the 8 twice, the 5 three times."),
                .text("r4c5 is 5. Its column and box agree."),
                .tip("When every cell has two notes but one with three, count that cell's digits in its row. The one seen three times goes in."),
            ]

        case .nakedQuad:
            var row = D.board(rows: 8...8)
            row.given("r8c2=6 r8c6=2")
            row.mark("r8c1=14 r8c3=47 r8c5=179 r8c8=19", .key)
            row.note("r8c4=345 r8c7=138 r8c9=578")
            var move = row
            move.remove("r8c4=4 r8c7=1 r8c9=7")
            return [
                .heading("Four cells, four digits"),
                .text("Four cells whose notes use only four digits are a **naked quad**. Those digits go from the rest of the row, column or box."),
                .diagram(row, caption: "Row 8. The yellow cells use only 1, 4, 7 and 9."),
                .diagram(move, caption: "So 1, 4, 7 and 9 go from the other three cells."),
                .diagram(move.applied(), caption: "That leaves a naked triple: 3, 5 and 8."),
                .text("Quads are rare and easy to miss."),
                .tip("In a row with many gaps, look for four cells using just four digits. The other cells may be easier to spot."),
            ]

        case .hiddenQuad:
            var row = D.board(rows: 9...9)
            row.given("r9c2=5 r9c8=1")
            row.note("r9c1=2347 r9c4=689 r9c6=267 r9c9=3489 r9c3=479 r9c5=479 r9c7=479")
            row.mark("r9c1=23 r9c4=68 r9c6=26 r9c9=38", .key)
            var move = row
            move.remove("r9c1=47 r9c4=9 r9c6=7 r9c9=49")
            return [
                .heading("Four digits, four cells"),
                .text("A **hidden quad** is four digits that fit only in the same four cells. Those cells' other notes go."),
                .diagram(row, caption: "Row 9. 2, 3, 6 and 8 fit only in r9c1, r9c4, r9c6 and r9c9."),
                .diagram(move, caption: "The four cells keep only 2, 3, 6 and 8."),
                .text("The other three cells are a naked triple: 4, 7 and 9. Look for whichever group is smaller."),
                .tip("When some digits keep to the same cells, check for a hidden quad, or the naked group left over."),
            ]

        default:
            return nil
        }
    }
}
