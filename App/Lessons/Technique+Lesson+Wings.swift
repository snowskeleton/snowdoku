import SudokuCore

/// Part 4 of the campaign: wings, remote pairs, empty rectangles, bigger fish and the
/// advanced unique rectangles.
extension Technique {
    var wingsLesson: [LessonBlock]? {
        typealias D = LessonDiagram
        switch self {
        case .xyWing:
            var wing = D.board()
            wing.tint("r2c2", .pattern)
            wing.tint("r2c7 r6c2", .house)
            wing.note("r2c2=12 r2c7=13 r6c2=23 r6c7=35")
            var caseA = wing
            caseA.mark("r2c2=1 r2c7=3", .a)
            var caseB = wing
            caseB.mark("r2c2=2 r6c2=3", .b)
            var move = wing
            move.mark("r2c7=3 r6c2=3", .key)
            move.remove("r6c7=3")
            move.arrow("r2c7", "r6c7")
            move.arrow("r6c2", "r6c7")
            return [
                .heading("A pivot and two pincers"),
                .text("An **XY-Wing** is three cells with two notes each. The middle one, the **pivot**, has say 1 and 2. It sees two **pincers**: one with 1 and 3, one with 2 and 3."),
                .diagram(wing, caption: "The pivot r2c2 (orange) has 1 and 2. It sees r2c7 (1 and 3) and r6c2 (2 and 3)."),

                .heading("Either way, a 3"),
                .text("The pivot is 1 or 2. Try both."),
                .diagram(caseA, caption: "If the pivot is 1, r2c7 is 3."),
                .diagram(caseB, caption: "If the pivot is 2, r6c2 is 3."),
                .text("Either way, a pincer is 3. So a cell that sees **both** pincers can't be 3."),
                .diagram(move, caption: "r6c7 sees r2c7 and r6c2. Its 3 goes."),
                .tip("Find a two-note cell. Look for two cells it sees, each sharing one of its digits, with the same other digit. Clear that digit from cells that see both."),
            ]

        case .xyzWing:
            var wing = D.board(rows: 1...3)
            wing.tint("r2c2", .pattern)
            wing.tint("r2c8 r3c1", .house)
            wing.note("r2c2=123 r2c8=13 r3c1=23 r2c1=35 r2c3=36")
            var move = wing
            move.mark("r2c2=3 r2c8=3 r3c1=3", .key)
            move.remove("r2c1=3 r2c3=3")
            return [
                .heading("A pivot with three digits"),
                .text("An **XYZ-Wing** is an XY-Wing whose pivot also has the third digit: 1, 2 and 3."),
                .diagram(wing, caption: "The pivot r2c2 has 1, 2 and 3. The pincers are r2c8 (1 and 3) and r3c1 (2 and 3)."),
                .text("If the pivot is 1, r2c8 is 3. If 2, r3c1 is 3. If 3, the pivot is. One of the three is always 3."),
                .text("So a cell must see all three to lose the 3. Those cells are nearly always in the pivot's box."),
                .diagram(move, caption: "r2c1 and r2c3 see the pivot, r3c1 and r2c8. Both lose the 3."),
                .tip("Find a three-note cell that sees two two-note cells. Look in its box for cells that see all three."),
            ]

        case .remotePair:
            var pair = D.board()
            pair.note("r1c2=38 r1c7=38 r6c7=38 r6c4=38")
            pair.tint("r1c2 r6c7", .house2)
            pair.tint("r1c7 r6c4", .house3)
            pair.link("r1c2", "r1c7", strong: false)
            pair.link("r1c7", "r6c7", strong: false)
            pair.link("r6c7", "r6c4", strong: false)
            pair.note("r6c2=389 r1c4=358")
            var move = pair
            move.remove("r6c2=38 r1c4=38")
            return [
                .heading("A chain of pairs"),
                .text("Find cells with the same two notes, say 3 and 8, each seeing the next. Two that see each other must differ: one 3, one 8."),
                .diagram(pair, caption: "Four cells with just 3 and 8, each seeing the next: r1c2, r1c7, r6c7, r6c4."),
                .text("Color them blue, green, blue, green. All blue cells are one digit, all green the other."),
                .text("A cell that sees blue **and** green sees a 3 and an 8. It can be neither."),
                .diagram(move, caption: "r6c2 and r1c4 each see r1c2 (blue) and r6c4 (green). Both lose 3 and 8."),
                .diagram(move.applied(), caption: "r6c2 is 9, and r1c4 is 5."),
                .text("The chain can branch. Color all of it first."),
                .tip("Find cells with the same two notes that see each other. Color them in turn. Cells that see both colors lose both digits."),
            ]

        case .wWing:
            var wing = D.board()
            wing.mark("r2c1=49 r8c6=49", .key)
            wing.tint(D.house("r5"), .house)
            wing.mark("r5c1=4 r5c6=4", .other)
            wing.chain("r2c1=4", "r5c1=4", "r5c6=4", "r8c6=4", firstStrong: false)
            wing.note("r8c1=29 r2c6=59")
            var move = wing
            move.remove("r8c1=9 r2c6=9")
            return [
                .heading("Two matching pairs, far apart"),
                .text("A **W-Wing** starts with two cells that have the same two notes, say 4 and 9, but don't see each other."),
                .text("Now find a strong link on one digit: a row, column or box where the 4 has two spots, one seeing each cell."),
                .diagram(wing, caption: "r2c1 and r8c6 both have 4 and 9. Row 5 has the 4 only in r5c1 and r5c6."),
                .text("One end of the link is 4. If r5c1, then r2c1 is 9. If r5c6, then r8c6 is 9. So **one of the pair cells is 9**."),
                .diagram(move, caption: "r8c1 and r2c6 see both pair cells. They lose the 9."),
                .tip("Find two far apart cells with the same two notes. Look for a strong link on one digit, one end seeing each."),
            ]

        case .emptyRectangle:
            var er = D.board()
            er.tint(D.house("b5"), .house)
            er.mark("r4c5=7 r5c4=7 r5c5=7 r5c6=7 r6c5=7", .key)
            er.tint(D.house("c8"), .house2)
            er.mark("r2c8=7 r5c8=7", .other)
            er.cands(7, "r2c5 r2c1 r8c5 r9c2")
            var move = er
            move.remove("r2c5=7")
            move.link("r5c8=7", "r2c8=7")
            return [
                .heading("A cross inside a box"),
                .text("Look at one digit in one box. If all its notes sit on one row and one column, like a plus or an L, the box's copy is on that row or column. The other corners are empty: an **empty rectangle**."),
                .diagram(er, caption: "Only 7s. In the middle box, every 7 is on row 5 or column 5."),

                .heading("Add a strong link"),
                .text("Now find a line outside the box where the digit has two spots, one on the box's row or column. Column 8 has the 7 only in r2c8 and r5c8. r5c8 is on row 5."),
                .text("Say r2c5 were 7. Then the box's 7 is on row 5. So r5c8 isn't 7, and r2c8 is. Now row 2 has two 7s. So **r2c5 isn't 7**."),
                .diagram(move, caption: "The 7 goes from r2c5."),
                .tip("Find a box where a digit makes a cross. Find a strong link in line with it. Where the other arm meets the link's far end, the digit goes."),
            ]

        case .swordfish:
            var fish = D.board()
            for r in ["r1", "r4", "r8"] { fish.tint(D.house(r), .house) }
            fish.mark("r1c2=5 r1c5=5 r4c5=5 r4c8=5 r8c2=5 r8c8=5", .key)
            fish.cands(5, "r3c2 r6c5 r9c8 r2c1 r7c4 r5c9 r9c6")
            var move = fish
            move.tints = [:]
            for c in ["c2", "c5", "c8"] { move.tint(D.house(c), .house2) }
            move.remove("r3c2=5 r6c5=5 r9c8=5")
            return [
                .heading("An X-Wing with three rows"),
                .text("An X-Wing uses two rows and two columns. A **swordfish** uses three of each."),
                .diagram(fish, caption: "Only 5s. Rows 1, 4 and 8 have their 5s only in columns 2, 5 and 8."),
                .text("The three rows need three 5s, all in columns 2, 5 and 8, one per column. So the rest of those columns can't have a 5."),
                .diagram(move, caption: "Remove the 5 from columns 2, 5 and 8, outside rows 1, 4 and 8."),
                .text("A row doesn't need all three columns. Two spots each is fine, as long as all fit in the same three columns."),
                .tip("For one digit, find three rows whose spots fit in three columns. Then try columns."),
            ]

        case .jellyfish:
            var fish = D.board()
            for r in ["r1", "r3", "r6", "r9"] { fish.tint(D.house(r), .house) }
            fish.mark("r1c1=8 r1c4=8 r3c6=8 r3c9=8 r6c1=8 r6c6=8 r9c4=8 r9c9=8", .key)
            fish.cands(8, "r5c1 r7c6 r2c9 r4c4 r2c3 r8c7")
            var move = fish
            move.remove("r5c1=8 r7c6=8 r2c9=8 r4c4=8")
            return [
                .heading("Four rows, four columns"),
                .text("One size bigger. Four rows keep a digit in four columns. The digit goes from the rest of those columns."),
                .diagram(fish, caption: "Rows 1, 3, 6 and 9 have their 8s only in columns 1, 4, 6 and 9."),
                .diagram(move, caption: "The 8 goes from the rest of columns 1, 4, 6 and 9."),
                .text("Jellyfish are rare. A smaller fish or a chain usually comes first."),
            ]

        case .uniqueRectangleMissing:
            var ur = D.board(rows: 1...3)
            ur.mark("r1c1=47 r1c4=47 r3c1=47", .key)
            ur.note("r3c4=79")
            ur.mark("r3c4=7", .key)
            ur.mark("r3c4=4", .ghost)
            var move = ur
            move.remove("r3c4=7")
            var done = move.applied()
            done.marks[D.ref("r3c4")] = nil
            done.notes[D.ref("r3c4")] = [9]
            return [
                .heading("A rectangle with a gap"),
                .text("The deadly pattern is about the **finished grid**, not your notes. If the corners end up only 4s and 7s, the swap still works, whatever notes you crossed out."),
                .text("So a rectangle counts even if a corner lost a digit to an earlier move. But not if a **given** blocks it (a given 4 in the corner's row, column or box)."),
                .diagram(ur, caption: "Three corners are 4 or 7. r3c4 has 7 and 9. Its 4 was removed by a move, not a given (dashed ring)."),
                .text("It's type 1 with a missing note. If r3c4 were 7, the corners could swap. So it can't be 7."),
                .diagram(move, caption: "The 7 goes."),
                .diagram(done, caption: "r3c4 is 9."),
                .text("Every type works this way. It's hard to see, because the missing digit isn't shown."),
                .tip("Find three corners in two boxes with the same pair. Check if the odd corner's missing digit was removed by a move, not a given."),
            ]

        case .uniqueRectangle3:
            var ur = D.board(rows: 1...3)
            ur.mark("r1c1=47 r1c4=47", .key)
            ur.note("r3c1=147 r3c4=247")
            ur.mark("r3c1=1 r3c4=2", .other)
            ur.mark("r3c8=12", .other)
            ur.note("r3c6=15 r3c9=29")
            var move = ur
            move.remove("r3c6=1 r3c9=2")
            return [
                .heading("The roof as one cell"),
                .text("In type 3, the two corners with extras, the **roof**, have different extras. One roof cell must take an extra."),
                .diagram(ur, caption: "The roof r3c1 and r3c4 adds 1 and 2. r3c8, in the same row, has just 1 and 2."),
                .text("So the roof acts like one cell with 1 and 2. With r3c8 it's a **naked pair** in row 3."),
                .diagram(move, caption: "1 and 2 go from the rest of row 3."),
                .text("The roof can join a naked triple or hidden group too. It counts as one cell."),
                .tip("If the roof cells share a row, column or box, treat their extras as one cell and look for a naked group."),
            ]

        case .uniqueRectangle6:
            var ur = D.board(rows: 1...3)
            ur.mark("r1c1=47 r3c4=47", .key)
            ur.note("r1c4=457 r3c1=467 r1c8=59 r3c7=68")
            ur.mark("r1c4=4 r3c1=4", .other)
            ur.tint(D.house("r1"), .house)
            ur.tint(D.house("r3"), .house)
            var move = ur
            move.remove("r1c4=4 r3c1=4")
            return [
                .heading("Plain corners on a diagonal"),
                .text("In type 6, the plain corners are opposite, and one digit makes an X-Wing on the rectangle: in both rows, the 4 fits only in the corners."),
                .diagram(ur, caption: "r1c1 and r3c4 are just 4 and 7. In rows 1 and 3, the 4 fits only in the corners."),
                .text("The 4s go on one diagonal. If on r1c4 and r3c1, both plain corners would be 7: the deadly pattern. So the 4s go on the plain corners."),
                .diagram(move, caption: "The 4 goes from r1c4 and r3c1."),
                .tip("Find a rectangle with plain corners opposite, where one digit fits only in the corners of both rows (or columns)."),
            ]

        default:
            return nil
        }
    }
}
