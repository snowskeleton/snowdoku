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
                .text("From here on, many techniques are about a single digit. A good habit is to look at one digit at a time and ignore every other note, the way these pictures do."),
                .text("Find two rows where your digit has exactly two spots each. If those spots fall in the same two columns, the four cells make the corners of a rectangle. That's an **X-Wing**."),
                .diagram(wing, caption: "Only the 4s are shown. Rows 2 and 7 each have the 4 in just two cells, and both pairs are in columns 3 and 8."),

                .heading("Two ways it can go"),
                .text("Row 2 needs a 4, so it goes in column 3 or column 8. Try both."),
                .diagram(caseA, caption: "If row 2's 4 is in column 3, row 7 can't use column 3 too, so its 4 goes in column 8."),
                .diagram(caseB, caption: "If row 2's 4 is in column 8, row 7's goes in column 3."),
                .text("Either way, the two rows put one 4 in column 3 and one in column 8. Each column only gets one 4, so the other cells of those two columns can't have it."),
                .diagram(move, caption: "Remove the 4 from columns 3 and 8, everywhere outside rows 2 and 7."),
                .diagram(move.applied(), caption: "The other 4s on the board aren't touched."),

                .heading("Rows or columns"),
                .text("It works just as well the other way round: two columns with the digit in only two cells each, lined up in the same two rows. Then the digit goes from the rest of those two rows."),
                .tip("Pick a digit and find the rows where it has exactly two spots. If two of them line up in the same columns, clear the digit from those columns. Then try it with columns."),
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
                .text("When a digit has exactly two spots in a house, one of them must be it. That's called a **strong link**: if one end isn't the digit, the other one is."),
                .text("A **skyscraper** is two strong links on the same digit, in two columns (or two rows), where one end of each sits in the same row."),
                .diagram(sky, caption: "Only the 6s are shown. Column 2 has the 6 in just two cells, and so does column 6. Their bottom ends are both in row 8."),

                .heading("The base and the tops"),
                .text("Think of the two columns as towers. Their bottom ends share row 8, and row 8 can only have one 6, so at most one bottom is a 6."),
                .text("Now follow the strong links. If column 2's bottom isn't the 6, its top is. If column 6's bottom isn't, its top is. At least one bottom is empty of the 6, so **at least one top is a 6**."),
                .diagram(linked, caption: "Solid lines are strong links (one end must be the 6). The dashed line joins two cells that can't both be the 6."),
                .text("Any cell that sees both tops would clash with whichever top turns out to be the 6. So it can't be a 6."),
                .diagram(move, caption: "The gray cells see both tops, r1c2 and r3c6. The 6s in r1c5 and r3c3 go."),
                .tip("For one digit, find two columns (or rows) with exactly two spots each, where one end lines up and the other doesn't. Clear the digit from cells that see both loose ends."),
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
                .text("A **2-string kite** uses two strong links on one digit, like a skyscraper, but one runs along a row and the other down a column. One end of each sits in the same box."),
                .diagram(kite, caption: "Only the 2s are shown. Row 1 has the 2 in just r1c2 and r1c8. Column 3 has it in just r2c3 and r7c3."),
                .text("r1c2 and r2c3 share the top left box, so they can't both be the 2. At least one of them isn't, and following its strong link, the far end of that string is. So **r1c8 or r7c3 is a 2**."),
                .diagram(linked, caption: "The two strings meet in the box: strong, weak, strong."),
                .text("r7c8 sees r1c8 down column 8 and r7c3 along row 7. Whichever far end is the 2, r7c8 can't be."),
                .diagram(move, caption: "The 2 goes from r7c8."),
                .tip("For one digit, pick a box with a few notes for it. Look for a row and a column leaving that box that each have exactly two spots, then check the cell where their far ends cross."),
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
                .text("Skyscrapers and kites are both the same shape underneath: a strong link, then a **weak link** (two cells that see each other, so they can't both be the digit), then another strong link. The general name for that shape is a **turbot fish**."),
                .text("The strong links can be in any kind of house, boxes included. Here's one that's neither a skyscraper nor a kite."),
                .diagram(fish, caption: "Only the 9s. Column 1 has the 9 in just two cells, and so does the middle box (blue). r4c1 and r4c5 share row 4."),
                .text("Walk along it. If r1c1 isn't the 9, then r4c1 is (column 1). Then r4c5 isn't (row 4). Then r6c6 is (the middle box). So **either r1c1 or r6c6 is the 9**."),
                .diagram(move, caption: "r1c6 sees r1c1 along row 1 and r6c6 down column 6, so it can't be 9."),
                .text("You'll often find a turbot fish when a box has a digit in just two cells: that box link can bridge two lines that never meet."),
                .tip("For one digit, look for two strong links whose ends see each other. Then check the cells that see both of the other ends."),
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
                .text("Sometimes an X-Wing is spoiled by one extra note. If the extra note, the **fin**, sits in the same box as one corner of the X-Wing, you can still use it, just not as much."),
                .diagram(fin, caption: "Only the 3s. Rows 2 and 6 would make an X-Wing on columns 2 and 7, except row 6 has an extra 3 in r6c8: the fin (purple), in the right box."),

                .heading("Either the fin, or the X-Wing"),
                .text("There are only two possibilities. If the fin isn't the 3, the X-Wing is perfect, and it removes the 3 from columns 2 and 7. If the fin is the 3, its box has its 3, and the other cells of that box can't be."),
                .text("A cell is only safe to clear if **both** cases rule it out: it has to be in one of the X-Wing's columns and in the fin's box."),
                .diagram(move, caption: "r4c7 is in column 7 and in the fin's box, so its 3 goes. r9c7 and r8c2 keep theirs: if the fin is the 3, nothing rules them out."),
                .tip("Look for an almost-X-Wing for one digit where the extra notes sit in one box, next to a corner. Only cells in that box can lose the digit."),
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
                .text("A **sashimi** X-Wing is a finned X-Wing with one corner gone entirely. The fin, in the missing corner's box, stands in for it."),
                .diagram(fish, caption: "Row 2 has the 3 in columns 2 and 7. Row 6 has it in column 2, plus two cells in the right box, but not in r6c7 itself."),
                .text("The reasoning is exactly the same. If neither fin cell is the 3, row 6's 3 is in column 2, so row 2's is in column 7. If a fin cell is the 3, the right box has its 3. Either way, r4c7 can't be a 3."),
                .diagram(move, caption: "Only cells in a pattern column and in the fins' box can be cleared."),
                .tip("Look for a row with the digit in just one corner of a would-be X-Wing, plus a cell or two in the same box as the missing corner."),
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
                .text("A proper sudoku has exactly one solution. The techniques in this chapter use that as a clue. (They're the only ones that do. If a puzzle had several solutions, they could go wrong.)"),
                .text("Picture four cells at the corners of a rectangle, on two rows, two columns, and **exactly two boxes**, holding just two digits, 4 and 7, diagonally."),
                .diagram(deadly, caption: "Four corners, two rows, two columns, two boxes."),
                .text("Swap the 4s and 7s, and every row, column, and box still has the same digits as before. If a puzzle reached this, it would have two solutions, so a proper puzzle never can. This is called the **deadly pattern**."),
                .diagram(swapped, caption: "The same rectangle swapped. Both work, so neither can be the only solution."),
                .text("Why two boxes? With the four corners spread over four boxes, a swap would change what each box holds, and the boxes would break it. In two boxes, each box loses a 4 and gains a 4 at the same time."),

                .heading("Avoiding it"),
                .text("Now say three corners have just the notes 4 and 7, and the fourth has 4, 7, and something else."),
                .diagram(ur, caption: "Three corners are 4 or 7. The fourth, r3c4, could be 4, 7, or 9."),
                .text("If r3c4 were 4 or 7, all four corners would hold only 4 and 7: the deadly pattern. Since the puzzle has one solution, that can't happen, so r3c4 must be its extra digit."),
                .diagram(move, caption: "Remove 4 and 7 from the fourth corner."),
                .diagram(move.applied(), caption: "r3c4 is a 9. This is a **unique rectangle**, type 1."),
                .tip("Look for three cells with the same two notes at three corners of a rectangle that covers two boxes. The fourth corner loses those two digits."),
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
                .text("In a type 2 unique rectangle, two corners are plain 4 and 7, and the other two, side by side, both have the same one extra digit."),
                .diagram(ur, caption: "The bottom corners, r3c1 and r3c4, are 4, 7, or 1."),
                .text("If neither bottom corner were a 1, all four corners would be 4 and 7: the deadly pattern. So at least one of them is the 1."),
                .text("Any cell that sees both of them would clash with that 1. Here they share row 3."),
                .diagram(move, caption: "The 1 goes from every other cell of row 3."),
                .tip("Look for a rectangle with two plain two-note corners and two corners that add the same single digit. Clear that digit from cells that see both."),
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
                .text("Type 5 is type 2 with the two extra-digit corners on opposite corners of the rectangle instead of side by side. (It also covers three corners with the same extra.)"),
                .diagram(ur, caption: "r1c4 and r3c1 both add a 9."),
                .text("Same argument: if neither were 9, the deadly pattern would form, so one of them is the 9. But diagonal corners share no house, so you need cells that see **both** of them."),
                .diagram(move, caption: "r1c3 sees r1c4 along row 1 and r3c1 in its box. r3c5 sees r3c1 along row 3 and r1c4 in its box. Both lose the 9."),
                .tip("When the extras are on diagonal corners, look in the two boxes for cells that share a row with one corner and a box with the other."),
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
                .text("In type 4, the two corners with extra notes have different extras. That alone isn't enough, but sometimes one of the rectangle's digits is stuck in those two corners."),
                .diagram(ur, caption: "In row 3, the 4 can only go in the two rectangle corners, r3c1 and r3c4."),
                .text("One of those two corners must be the 4. If the other were the 7, all four corners would be 4 and 7: the deadly pattern. So neither of them can be the 7."),
                .diagram(move, caption: "Remove 7 from both bottom corners."),
                .tip("In a rectangle with two plain corners, check whether one of the two digits has a strong link between the other two corners. If it does, remove the other digit from both."),
            ]

        case .bugPlusOne:
            var row = D.board(rows: 4...4)
            row.given("r4c2=1 r4c4=3 r4c6=4 r4c7=6 r4c8=7 r4c9=9")
            row.note("r4c1=25 r4c3=58 r4c5=258")
            row.mark("r4c5=5", .key)
            row.tint("r4c5", .target)
            return [
                .heading("A grave to avoid"),
                .text("BUG stands for **Bivalue Universal Grave**. Imagine a board where every empty cell has exactly two notes, and every note appears exactly twice in each row, column, and box. That board could always be finished in two different ways, so a puzzle with one solution never gets there."),
                .text("Late in a hard puzzle, you sometimes get very close: every empty cell has two notes, except one cell with three."),
                .heading("The odd one out"),
                .text("That cell is the only thing keeping the grave away. In its row, its column, and its box, two of its digits appear exactly twice, like everywhere else. The third appears three times. That's the digit that has to go there, because any other choice leaves a grave."),
                .diagram(row, caption: "Row 4 of a nearly finished board. The 2 appears twice in the row, the 8 twice, and the 5 three times."),
                .text("r4c5 must be the 5. You can check its column and its box too: in each, the 5 will be the digit that shows up three times."),
                .tip("When almost every empty cell has two notes and exactly one has three, count its digits in its row. The one that appears three times goes in."),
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
                .text("Pairs and triples keep going: four cells in a house whose notes together use only four digits make a **naked quad**. The four digits fill those four cells, so they go from the rest of the house."),
                .diagram(row, caption: "Row 8. The yellow cells use only 1, 4, 7, and 9 between them."),
                .diagram(move, caption: "So 1, 4, 7, and 9 go from the other three cells."),
                .diagram(move.applied(), caption: "Which leaves a naked triple: 3, 5, and 8."),
                .text("Quads are rare and easy to miss, because the four cells usually mix two-, three-, and four-note cells."),
                .tip("In a house with many empty cells, look for four of them whose notes add up to only four digits. Often the other cells, a smaller group, are easier to spot."),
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
                .text("A **hidden quad** is four digits that can only go in the same four cells of a house. Those cells hold those four digits, so their other notes go."),
                .diagram(row, caption: "Row 9. The 2, 3, 6, and 8 only appear in r9c1, r9c4, r9c6, and r9c9."),
                .diagram(move, caption: "The four cells keep only 2, 3, 6, and 8."),
                .text("Look at the other three cells: they're a naked triple of 4, 7, and 9. A hidden quad always comes with a naked group in the rest of the house, and the smaller one is usually easier to find."),
                .tip("When one group of digits keeps to the same cells of a house, check for a hidden quad, or look for the naked group in the cells that are left."),
            ]

        default:
            return nil
        }
    }
}
