import SudokuCore

/// Part 5 of the campaign: hidden and avoidable rectangles, coloring, X- and XY-Chains, the
/// WXYZ-Wing, finned swordfish and jellyfish, and nice loops.
extension Technique {
    var chainsLesson: [LessonBlock]? {
        typealias D = LessonDiagram
        switch self {
        case .hiddenRectangle:
            var hr = D.board(rows: 1...6)
            hr.mark("r1c1=47", .key)
            hr.note("r1c4=479 r3c1=478 r3c4=247 r3c7=289 r6c4=12")
            hr.mark("r1c4=4 r3c1=4 r3c4=4", .other)
            hr.tint(D.house("r3"), .house)
            hr.tint(D.cells("r1c4 r2c4 r4c4 r5c4 r6c4"), .house)
            var move = hr
            move.remove("r3c4=7")
            return [
                .heading("A rectangle held together by links"),
                .text("A **hidden rectangle** needs only one plain corner. The rest of the deadly pattern is built from strong links."),
                .diagram(hr, caption: "r1c1 is plain 4 and 7. Across from it, r3c4: in its row and in its column, the 4 can only go in the rectangle's corners."),
                .text("Suppose r3c4 were 7. Then it isn't 4, so row 3's 4 goes in r3c1 and column 4's 4 goes in r1c4. Then r1c1 can't be 4 (row 1 has one), so it's 7. That leaves the four corners as 7, 4, 4, 7: the deadly pattern."),
                .text("A proper puzzle can't have that, so **r3c4 isn't 7**."),
                .diagram(move, caption: "The 7 goes from the corner opposite the plain one."),
                .tip("Find a plain two-note cell at one corner of a rectangle on two boxes. At the opposite corner, check whether one of the two digits has strong links along both its row and its column."),
            ]

        case .avoidableRectangle:
            var ar = D.board(rows: 1...3)
            ar.solved("r1c1=4 r1c4=7 r3c4=4")
            ar.given("r2c2=1 r1c8=3 r3c6=5")
            ar.tint("r1c1 r1c4 r3c4 r3c1", .pattern)
            ar.note("r3c1=79")
            var move = ar
            move.remove("r3c1=7")
            return [
                .heading("Deadly patterns you filled in"),
                .text("Unique rectangles look at notes. An **avoidable rectangle** looks at digits you've placed yourself. Givens can't move, but your own digits are only right because the puzzle has one solution, so they can form a deadly pattern too."),
                .diagram(ar, caption: "Black digits are givens; green ones you filled in. Three corners of a rectangle on two boxes are your 4, 7, and 4."),
                .text("If the fourth corner, r3c1, were a 7, the four corners would be 4, 7, 7, 4, none of them given. You could swap every 4 and 7 among them and the puzzle would still work. Two solutions: impossible."),
                .diagram(move, caption: "So r3c1 isn't 7."),
                .tip("Look at rectangles on two boxes where three corners are digits you placed, two the same on a diagonal. The fourth corner can't take the other digit."),
            ]

        case .avoidableRectangle2:
            var ar = D.board(rows: 1...3)
            ar.solved("r1c1=4 r1c4=7")
            ar.tint("r1c1 r1c4 r3c1 r3c4", .pattern)
            ar.note("r3c1=79 r3c4=49 r3c7=29")
            ar.mark("r3c1=9 r3c4=9", .other)
            var move = ar
            move.remove("r3c7=9")
            return [
                .heading("Two filled, two open"),
                .text("Here two corners on one side of the rectangle are your own digits, 4 and 7. Across from them, the open corners each have the digit that would complete a swap, plus the same extra digit."),
                .diagram(ar, caption: "r3c1, under your 4, has 7 and 9. r3c4, under your 7, has 4 and 9."),
                .text("If neither open corner were 9, they'd be 7 and 4, and the four cells could swap 4s and 7s: two solutions. So one of them is the 9, and any cell seeing both can't be."),
                .diagram(move, caption: "The 9 goes from the rest of row 3."),
                .tip("Check your own placed digits for rectangles on two boxes, with two matching open corners across from them that share an extra digit."),
            ]

        case .simpleColoring:
            var color = D.board()
            color.mark("r1c2=6 r5c7=6", .a)
            color.mark("r1c7=6 r5c3=6", .b)
            color.chain("r1c2=6", "r1c7=6", "r5c7=6", "r5c3=6", firstStrong: true)
            color.links = color.links.map { var l = $0; l.strong = true; return l }
            color.cands(6, "r3c3 r8c5 r7c9")
            var move = color
            move.tint("r3c3", .ruledOut)
            move.remove("r3c3=6")
            return [
                .heading("Two colors for one digit"),
                .text("Pick a digit and start at one of its strong links (a house where it has exactly two spots). Color one end blue and the other green. Then follow every strong link from those cells, alternating colors: the far end of a link always gets the other color."),
                .diagram(color, caption: "Only the 6s. Row 1, column 7, and row 5 each have the 6 in just two cells. Their ends alternate blue and green."),
                .text("Along every link, one end is the 6 and the other isn't. So in the finished puzzle, **either every blue cell is a 6 or every green cell is**."),
                .heading("Trapped cells"),
                .text("A cell outside the chain that sees a blue cell and a green cell will see a 6 either way. It can't be a 6."),
                .diagram(move, caption: "r3c3 sees r1c2 (blue) in its box and r5c3 (green) in its column. Its 6 goes."),
                .tip("Color a digit's strong links in two alternating colors. Then look for other cells that see one cell of each color."),
            ]

        case .colorWrap:
            var wrap = D.board()
            wrap.tint(D.house("b1"), .house)
            wrap.mark("r1c1=2 r7c5=2 r3c2=2", .a)
            wrap.mark("r1c5=2 r7c2=2", .b)
            wrap.chain("r1c1=2", "r1c5=2", "r7c5=2", "r7c2=2", "r3c2=2")
            wrap.links = wrap.links.map { var l = $0; l.strong = true; return l }
            var done = wrap
            done.remove("r1c1=2 r7c5=2 r3c2=2")
            done = done.applied(placing: "r1c5=2 r7c2=2")
            done.links = []
            return [
                .heading("When a color clashes"),
                .text("Color a digit's strong links as for simple coloring. One color holds the digit everywhere, the other nowhere."),
                .text("Now check each house. If two cells of the **same** color share a house, that color can't be the true one: it would put the digit in that house twice."),
                .diagram(wrap, caption: "Only the 2s, colored along four strong links. Two blue cells, r1c1 and r3c2, share the top left box."),
                .text("So blue is false everywhere, and green is true everywhere: every green cell is a 2, and every blue cell loses its 2."),
                .diagram(done, caption: "The green cells become 2s; the blue 2s go."),
                .tip("After coloring a digit, check every row, column, and box for two cells of the same color. That color is false."),
            ]

        case .multiColoring:
            var multi = D.board()
            multi.mark("r1c1=5", .a)
            multi.mark("r1c8=5", .b)
            multi.mark("r3c2=5", .c)
            multi.mark("r8c2=5", .d)
            multi.link("r1c1=5", "r1c8=5")
            multi.link("r3c2=5", "r8c2=5")
            multi.link("r1c1=5", "r3c2=5", strong: false)
            multi.cands(5, "r8c8 r5c5 r6c4")
            var move = multi
            move.remove("r8c8=5")
            return [
                .heading("Two chains at once"),
                .text("Sometimes a digit has two separate chains of strong links that never join. Color each with its own pair of colors: blue and green for one, pink and teal for the other."),
                .diagram(multi, caption: "Row 1 links r1c1 (blue) and r1c8 (green). Column 2 links r3c2 (pink) and r8c2 (teal). Blue and pink share the top left box."),
                .text("Blue and pink can't both be the 5, since they see each other. So at least one of them is false, which makes its partner true: **green or teal holds the 5**."),
                .diagram(move, caption: "r8c8 sees green r1c8 up column 8 and teal r8c2 along row 8, so it loses the 5."),
                .text("There's a second use: if one color sees both colors of the other chain, it can't be true, because one of those two colors always is."),
                .tip("When one digit has two separate colored chains, look for cells of the two chains that see each other. Their partner colors can't both be false."),
            ]

        case .xChain:
            var chain = D.board()
            chain.mark("r1c2=8 r6c2=8 r6c8=8 r9c8=8 r9c4=8 r3c4=8", .key)
            chain.chain("r1c2=8", "r6c2=8", "r6c8=8", "r9c8=8", "r9c4=8", "r3c4=8")
            chain.cands(8, "r1c5 r3c3 r5c6 r7c1")
            var move = chain
            move.tints = [:]
            move.tint("r1c2 r3c4", .pattern)
            move.remove("r1c5=8 r3c3=8")
            return [
                .heading("A longer turbot fish"),
                .text("An **X-Chain** is a chain on one digit that alternates strong links (one of the two must be it) and weak links (they can't both be it), starting and ending with a strong link. A turbot fish is the shortest one."),
                .diagram(chain, caption: "Only the 8s. Columns 2, 8, and 4 are strong links, joined by rows 6 and 9."),
                .text("Walk it from one end. If r1c2 isn't 8, r6c2 is, so r6c8 isn't, so r9c8 is, so r9c4 isn't, so r3c4 is. **One of the two ends is always an 8.**"),
                .diagram(move, caption: "Cells seeing both ends, r1c2 and r3c4, lose the 8: r1c5 and r3c3."),
                .text("Chains can be as long as you like, as long as they alternate and start and end strong. Long ones are hard to see, so build them a link at a time."),
                .tip("For one digit, start at a strong link and hop: strong, weak, strong, weak, strong. At each strong end, check the cells that see both ends."),
            ]

        case .xyChain:
            var chain = D.board()
            chain.note("r1c1=15 r1c5=57 r6c5=37 r6c8=13 r1c8=14 r6c1=19")
            chain.tint("r1c1 r1c5 r6c5 r6c8", .house)
            chain.chain("r1c1=1", "r1c1=5", "r1c5=5", "r1c5=7", "r6c5=7", "r6c5=3", "r6c8=3", "r6c8=1")
            chain.mark("r1c1=1 r6c8=1", .key)
            var move = chain
            move.remove("r1c8=1 r6c1=1")
            return [
                .heading("A chain of two-note cells"),
                .text("An **XY-Chain** runs through cells with two notes each, every cell seeing the next and sharing a digit with it. It starts and ends with the same digit."),
                .diagram(chain, caption: "r1c1 (1, 5) to r1c5 (5, 7) to r6c5 (7, 3) to r6c8 (3, 1). It starts and ends with a 1."),
                .text("If r1c1 isn't 1, it's 5. Then r1c5 isn't 5, so it's 7. Then r6c5 isn't 7, so it's 3. Then r6c8 isn't 3, so it's 1. **One of the two ends is a 1.**"),
                .text("Inside a two-note cell, the link is strong: if it isn't one digit, it's the other. Between cells, the link is weak. That's why the chain alternates."),
                .diagram(move, caption: "r1c8 and r6c1 each see both ends, so they lose the 1."),
                .text("An XY-Wing is the shortest XY-Chain: three cells."),
                .tip("Start at a two-note cell and hop to cells that see it and share one digit, always leaving by the digit you didn't arrive on. When you get back to your starting digit, check cells that see both ends."),
            ]

        case .wxyzWing:
            var wing = D.board(rows: 1...3)
            wing.note("r1c1=14 r3c2=24 r1c8=34 r1c2=123 r1c3=46")
            wing.tint("r1c1 r3c2 r1c8 r1c2", .house)
            wing.mark("r1c1=4 r3c2=4 r1c8=4", .key)
            var move = wing
            move.remove("r1c3=4")
            return [
                .heading("Four cells, four digits"),
                .text("A **WXYZ-Wing** is four cells with four digits between them. One digit, here 4, is the one that matters. Each of the other three digits only appears in cells that see each other."),
                .diagram(wing, caption: "The four cells use 1, 2, 3, and 4. The 1s (r1c1, r1c2) see each other, so do the 2s (r3c2, r1c2), and so do the 3s (r1c2, r1c8)."),
                .text("Suppose none of the cells with a 4 were the 4. Then the four cells would have to be filled with just 1, 2, and 3. But each of those digits can only be used once among them, because its cells all see each other. Three digits can't fill four cells, so **one of the yellow 4s is the 4**."),
                .diagram(move, caption: "r1c3 sees all three 4s (two in its box, one in its row), so it can't be 4."),
                .text("By eye this is hard to spot. Look for a small cluster of cells around one box that use four digits between them."),
                .tip("Find four cells, mostly in one box, with four digits between them. Check that every digit but one has all its cells seeing each other. Clear that last digit from cells seeing all its copies."),
            ]

        case .finnedSwordfish:
            var fish = D.board()
            for r in ["r1", "r5", "r8"] { fish.tint(D.house(r), .house) }
            fish.tint(D.house("b9"), .fin)
            fish.mark("r1c2=9 r1c5=9 r5c5=9 r5c8=9 r8c2=9 r8c8=9", .key)
            fish.mark("r8c9=9", .fin)
            fish.cands(9, "r9c8 r3c8 r6c2 r4c3")
            var move = fish
            move.remove("r9c8=9")
            return [
                .heading("A finned fish, bigger"),
                .text("Any fish can have a fin. A **finned swordfish** is a swordfish with one or two extra notes, all in one box beside a corner of the pattern."),
                .diagram(fish, caption: "Rows 1, 5, and 8 would make a swordfish on columns 2, 5, and 8, except for the fin r8c9 (purple)."),
                .text("Same reasoning as a finned X-Wing. If the fin isn't the 9, the swordfish works and clears columns 2, 5, and 8. If the fin is the 9, its box is cleared. Only cells in a fish column **and** in the fin's box are safe to clear."),
                .diagram(move, caption: "r9c8 is in column 8 and in the fin's box: its 9 goes. r3c8 and r6c2 keep theirs."),
                .tip("Look for an almost-swordfish where the stray notes sit in one box next to a corner. Only cells in that box can lose the digit."),
            ]

        case .sashimiSwordfish:
            var fish = D.board()
            for r in ["r1", "r5", "r8"] { fish.tint(D.house(r), .house) }
            fish.tint(D.house("b9"), .fin)
            fish.mark("r1c2=9 r1c5=9 r5c5=9 r5c8=9 r8c2=9", .key)
            fish.mark("r8c7=9 r8c9=9", .fin)
            fish.cands(9, "r9c8 r3c8 r6c2")
            var move = fish
            move.remove("r9c8=9")
            return [
                .heading("A corner missing"),
                .text("A **sashimi swordfish** is a finned swordfish with one corner empty: the fins in that corner's box take its place."),
                .diagram(fish, caption: "Row 8 has its 9 in column 2 and in two fin cells, but not in r8c8."),
                .text("If neither fin is the 9, row 8's 9 is in column 2 and the swordfish holds. If a fin is the 9, the bottom right box has its 9. Either way r9c8 can't be 9."),
                .diagram(move, caption: "The 9 goes from r9c8."),
            ]

        case .finnedJellyfish:
            var fish = D.board()
            for r in ["r1", "r3", "r6", "r9"] { fish.tint(D.house(r), .house) }
            fish.tint(D.house("b9"), .fin)
            fish.mark("r1c1=8 r1c4=8 r3c6=8 r3c9=8 r6c1=8 r6c6=8 r9c4=8 r9c9=8", .key)
            fish.mark("r9c8=8", .fin)
            fish.cands(8, "r8c9 r2c9 r5c1")
            var move = fish
            move.remove("r8c9=8")
            return [
                .heading("Four rows and a fin"),
                .text("A **finned jellyfish** is a jellyfish with a fin. The rule doesn't change: only cells in a fish column and in the fin's box can be cleared."),
                .diagram(fish, caption: "Rows 1, 3, 6, and 9 keep their 8s in columns 1, 4, 6, and 9, plus the fin r9c8."),
                .diagram(move, caption: "r8c9 is in column 9 and in the fin's box. r2c9 and r5c1 keep their 8s."),
            ]

        case .sashimiJellyfish:
            var fish = D.board()
            for r in ["r1", "r3", "r6", "r9"] { fish.tint(D.house(r), .house) }
            fish.tint(D.house("b9"), .fin)
            fish.mark("r1c1=8 r1c4=8 r3c6=8 r3c9=8 r6c1=8 r6c6=8 r9c4=8", .key)
            fish.mark("r9c7=8 r9c8=8", .fin)
            fish.cands(8, "r8c9 r2c9")
            var move = fish
            move.remove("r8c9=8")
            return [
                .heading("Four rows, a corner missing"),
                .text("And a **sashimi jellyfish** is a finned jellyfish with an empty corner, r9c9 here, covered by fins in its box."),
                .diagram(move, caption: "Fins r9c7 and r9c8 stand in for r9c9. r8c9 loses its 8."),
            ]

        case .niceLoop:
            var loop = D.board()
            loop.note("r1c1=12 r1c6=25 r5c6=59 r5c1=19")
            loop.tint("r1c1 r1c6 r5c6 r5c1", .house)
            loop.chain("r1c1=1", "r1c1=2", "r1c6=2", "r1c6=5", "r5c6=5", "r5c6=9", "r5c1=9", "r5c1=1", "r1c1=1")
            loop.note("r1c8=27 r8c6=35 r5c8=49 r7c1=16")
            var move = loop
            move.remove("r1c8=2 r8c6=5 r5c8=9 r7c1=1")
            return [
                .heading("A chain that closes"),
                .text("Sometimes a chain comes back to where it started, with the strong and weak links still alternating all the way round. That's a **nice loop**."),
                .diagram(loop, caption: "Four two-note cells in a loop: r1c1 (1, 2), r1c6 (2, 5), r5c6 (5, 9), r5c1 (9, 1). Strong links inside each cell, weak links between them."),
                .text("Because the loop closes cleanly, you can start anywhere and go either way, and it always works. That makes every weak link in it behave like a strong one: of the two notes it joins, **exactly one** is true."),
                .text("Take the weak link between r1c1 and r1c6 on the 2. One of them is the 2. So no other cell of row 1 can be."),
                .diagram(move, caption: "Each weak link clears its house: the 2 from row 1, the 5 from column 6, the 9 from row 5, the 1 from column 1."),
                .text("The loop doesn't have to use two-note cells. Any alternating chain that closes back on itself works the same way."),
                .tip("While following a chain, notice when it comes back to its start with the links still alternating. Then every weak link in it clears its house."),
            ]

        default:
            return nil
        }
    }
}
