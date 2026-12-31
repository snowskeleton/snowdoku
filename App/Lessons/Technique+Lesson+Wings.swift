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
                .text("An **XY-Wing** is three cells with two notes each. The middle one, the **pivot**, has two digits, say 1 and 2. It sees two other cells, the **pincers**: one has 1 and 3, the other 2 and 3. Both pincers share the same third digit, 3."),
                .diagram(wing, caption: "The pivot r2c2 (orange) has 1 and 2. It sees r2c7 (1 and 3) along row 2 and r6c2 (2 and 3) down column 2."),

                .heading("Either way, a 3"),
                .text("The pivot is either 1 or 2. Follow each case."),
                .diagram(caseA, caption: "If the pivot is 1, r2c7 can't be 1, so it's 3."),
                .diagram(caseB, caption: "If the pivot is 2, r6c2 can't be 2, so it's 3."),
                .text("Whatever the pivot is, one of the pincers is a 3. So any cell that sees **both** pincers can't be a 3."),
                .diagram(move, caption: "r6c7 sees r2c7 down column 7 and r6c2 along row 6. Its 3 goes."),
                .tip("Find a cell with two notes. Among the cells it sees, look for two more two-note cells that each share one of its digits and have the same third digit. Clear that digit from cells seeing both."),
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
                .text("An **XYZ-Wing** is an XY-Wing whose pivot also has the third digit. Here the pivot has 1, 2, and 3, and the pincers have 1 and 3, and 2 and 3."),
                .diagram(wing, caption: "The pivot r2c2 has 1, 2, and 3. The pincers are r2c8 (1 and 3) and r3c1 (2 and 3)."),
                .text("Now there are three cases. If the pivot is 1, r2c8 is 3. If it's 2, r3c1 is 3. And if it's 3, the pivot itself is the 3. One of the three cells is always the 3."),
                .text("So a cell can only lose the 3 if it sees all three: the pivot and both pincers. Those cells are nearly always in the pivot's box."),
                .diagram(move, caption: "r2c1 and r2c3 see the pivot and r3c1 in the box, and r2c8 along row 2. Both lose the 3."),
                .tip("Find a three-note cell that sees two two-note cells, each sharing two of its digits. Look in the pivot's box for cells that see all three."),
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
                .text("Find cells that all have exactly the same two notes, say 3 and 8, where each one sees the next. Two such cells that see each other must be opposite: one 3 and one 8."),
                .diagram(pair, caption: "Four cells with just 3 and 8, each seeing the next: r1c2, r1c7, r6c7, r6c4."),
                .text("So color them alternately, blue and green. All the blue cells hold one digit and all the green cells hold the other. You don't know which is which, but you know they're different."),
                .text("Any cell that sees a blue cell **and** a green cell sees a 3 and an 8. It can be neither."),
                .diagram(move, caption: "r6c2 sees r1c2 (blue) and r6c4 (green). r1c4 sees r1c2 (blue) and r6c4 (green) too. Both lose 3 and 8."),
                .diagram(move.applied(), caption: "r6c2 is a 9, and r1c4 is a 5."),
                .text("The network doesn't have to be a single line; it can branch. Color the whole thing before you look for cells that see both colors."),
                .tip("Look for several cells with the same two notes linked by seeing each other. Color them alternately, then clear both digits from any cell that sees both colors."),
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
                .text("A **W-Wing** starts with two cells that have the same two notes, say 4 and 9, but don't see each other. On their own, they tell you nothing."),
                .text("Now look for a strong link on one of their digits between them: a house where the 4 has exactly two spots, one seeing the first cell and one seeing the second."),
                .diagram(wing, caption: "r2c1 and r8c6 both have 4 and 9. Row 5 has the 4 in just r5c1 and r5c6, in line with each of them."),
                .text("One end of row 5's link is the 4. If it's r5c1, then r2c1 (same column) can't be 4, so it's 9. If it's r5c6, then r8c6 can't be 4, so it's 9. Either way, **one of the two pair cells is a 9**."),
                .diagram(move, caption: "Cells that see both pair cells lose the 9: r8c1 and r2c6."),
                .tip("Find two cells with the same two notes that don't share a house. Then look for a house where one of their digits has exactly two spots, one seeing each cell."),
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
                .text("Look at one digit in one box. If all its notes there lie on one row and one column of the box, in a plus or an L shape, the box's copy will be on that row or on that column. The other corners of the box are empty of it, which gives the pattern its name: an **empty rectangle**."),
                .diagram(er, caption: "Only the 7s. In the middle box, every 7 is on row 5 or column 5."),

                .heading("Add a strong link"),
                .text("Now find a line outside the box where the digit has exactly two spots, one of them on the box's row or column. Here column 8 has the 7 only in r2c8 and r5c8, and r5c8 is on row 5."),
                .text("Suppose r2c5 were a 7. Then column 5 has its 7, so the box can't use column 5, and its 7 must go on row 5. Then row 5 has its 7 inside the box, so r5c8 isn't a 7, so r2c8 is. But r2c8 and r2c5 are both in row 2: two 7s. That can't be, so **r2c5 isn't a 7**."),
                .diagram(move, caption: "The 7 goes from r2c5, where column 5 of the box meets the far end of column 8's link."),
                .tip("Find a box where one digit forms a cross. Then look for a line with exactly two spots for it, one in line with the cross. The cell where the cross's other line meets the link's far end loses the digit."),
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
                .text("An X-Wing uses two rows whose spots for a digit fall in two columns. A **swordfish** uses three rows whose spots fall in three columns."),
                .diagram(fish, caption: "Only the 5s. Rows 1, 4, and 8 have their 5s only in columns 2, 5, and 8."),
                .text("The three rows need three 5s. They can only put them in columns 2, 5, and 8, and no column can take two. So each of those columns gets exactly one of the rows' 5s, and the columns' other cells can't have one."),
                .diagram(move, caption: "Remove the 5 from columns 2, 5, and 8 outside rows 1, 4, and 8."),
                .text("A row doesn't need all three columns. Here each row has only two spots, and the pattern still works, as long as all of them fit inside the same three columns."),
                .tip("Pick a digit and look for three rows whose spots for it span just three columns between them. Then try three columns."),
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
                .text("The same idea one size bigger. If four rows keep a digit inside the same four columns, those rows fill the four columns with it, and the digit goes from the rest of those columns."),
                .diagram(fish, caption: "Rows 1, 3, 6, and 9 have their 8s only in columns 1, 4, 6, and 9."),
                .diagram(move, caption: "The 8 goes from the rest of columns 1, 4, 6, and 9."),
                .text("Jellyfish are rare. Usually a smaller fish or a chain shows up first."),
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
                .text("Unique rectangles so far needed every corner to still show both digits. But the deadly pattern is about the **finished grid**, not your notes. If the four corners ended up holding only 4 and 7, the swap would still give a second solution, whatever notes you'd crossed out along the way."),
                .text("So a rectangle still counts when a corner has lost one of its digits to an earlier step. What must not have happened is a **given** ruling that digit out (a given 4 in the corner's row, column, or box), because then the swap could never work."),
                .diagram(ur, caption: "Three corners are 4 or 7. r3c4 has 7 and 9: its 4 was crossed out earlier by a move, not by a given (the dashed ring)."),
                .text("It's a type 1 rectangle with a missing note. If r3c4 were 7, the corners would finish as 4s and 7s and could swap. So r3c4 can't be 7."),
                .diagram(move, caption: "The 7 goes."),
                .diagram(done, caption: "r3c4 is a 9."),
                .text("Every rectangle type works this way. The hard part is noticing it, because the missing digit isn't on the board any more."),
                .tip("Look for three or more corners of a rectangle on two boxes that share a pair. Then check whether the odd corner's missing digit was crossed out by a move rather than blocked by a given."),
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
                .text("In type 3, the two corners with extras, the **roof**, have different extra digits. To avoid the deadly pattern, at least one roof cell has to take one of its extras."),
                .diagram(ur, caption: "The roof r3c1 and r3c4 adds 1 and 2. r3c8, in the same row, has just 1 and 2."),
                .text("So the roof behaves like a single cell with notes 1 and 2: one of those digits will be in it. Put that together with r3c8, which also has just 1 and 2, and you have a **naked pair** across row 3: between them, the roof and r3c8 hold the row's 1 and 2."),
                .diagram(move, caption: "1 and 2 go from the rest of row 3."),
                .text("The roof's extras can join a naked triple or a hidden subset the same way. They count as one cell."),
                .tip("When the roof cells share a row, column, or box, treat their extras as one cell and look for a naked subset with it."),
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
                .text("In type 6, the two plain corners are diagonal, and one of the rectangle's digits makes an X-Wing on it: in both rows, the 4 can only go in the rectangle's corners."),
                .diagram(ur, caption: "r1c1 and r3c4 are plain 4 and 7. In rows 1 and 3, the 4 only appears in the four corners."),
                .text("So the 4s go on one diagonal or the other. If they went on r1c4 and r3c1, the plain corners would both be 7, and the four corners would hold only 4s and 7s: the deadly pattern. So the 4s go on the plain diagonal."),
                .diagram(move, caption: "The 4 goes from r1c4 and r3c1."),
                .tip("Look for a rectangle with plain corners on a diagonal where one digit only appears in the corners of both rows (or both columns)."),
            ]

        default:
            return nil
        }
    }
}
