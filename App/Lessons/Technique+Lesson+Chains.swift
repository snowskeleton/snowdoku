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
                .text("A **hidden rectangle** needs one plain corner. Strong links make the rest."),
                .diagram(hr, caption: "r1c1 is just 4 and 7. Across from it is r3c4. In its row and column, the 4 fits only in the corners."),
                .text("Say r3c4 were 7. Then row 3's 4 is in r3c1, and column 4's 4 is in r1c4. So r1c1 is 7. The corners are 7, 4, 4, 7: the deadly pattern."),
                .text("That can't happen, so **r3c4 isn't 7**."),
                .diagram(move, caption: "The 7 goes from the corner across from the plain one."),
                .tip("Find a plain two-note corner of a rectangle in two boxes. At the opposite corner, check if one digit has strong links in its row and column."),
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
                .text("An **avoidable rectangle** looks at digits you placed. Givens can't move, but your digits can form a deadly pattern too."),
                .diagram(ar, caption: "Black digits are givens. Green ones you placed. Three corners are your 4, 7 and 4."),
                .text("If r3c1 were 7, the corners would be 4, 7, 7, 4, none given. They could swap. Two answers: can't happen."),
                .diagram(move, caption: "So r3c1 isn't 7."),
                .tip("Find a rectangle in two boxes with three corners you placed, two the same across. The fourth can't take the other digit."),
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
                .text("Two corners on one side are your 4 and 7. The open corners across have the digit that would allow a swap, plus the same extra."),
                .diagram(ar, caption: "r3c1, under your 4, has 7 and 9. r3c4, under your 7, has 4 and 9."),
                .text("If neither were 9, the cells could swap: two answers. So one is 9, and cells seeing both can't be."),
                .diagram(move, caption: "The 9 goes from the rest of row 3."),
                .tip("Check your placed digits for rectangles in two boxes, with two open corners across that share an extra digit."),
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
                .text("Pick a digit and a strong link. Color one end blue, the other green. Follow each link from there, switching colors."),
                .diagram(color, caption: "Only 6s. Row 1, column 7 and row 5 each have the 6 in two cells. The ends alternate blue and green."),
                .text("Each link has one 6. So **every blue cell is 6, or every green cell is**."),
                .heading("Trapped cells"),
                .text("A cell that sees blue and green sees a 6 either way. It can't be 6."),
                .diagram(move, caption: "r3c3 sees r1c2 (blue) and r5c3 (green). Its 6 goes."),
                .tip("Color a digit's strong links in two colors. Find cells that see both colors."),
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
                .text("Color a digit's strong links. One color has the digit everywhere, the other nowhere."),
                .text("If two cells of the **same** color share a row, column or box, that color is wrong. It would put the digit there twice."),
                .diagram(wrap, caption: "Only 2s. Two blue cells, r1c1 and r3c2, share a box."),
                .text("So blue is wrong and green is right. Green cells are 2. Blue cells lose the 2."),
                .diagram(done, caption: "Green cells become 2s. Blue 2s go."),
                .tip("After coloring, look for two cells of one color in the same row, column or box. That color is wrong."),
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
                .text("A digit can have two chains that never join. Give each its own colors: blue and green, pink and teal."),
                .diagram(multi, caption: "Row 1 links r1c1 (blue) and r1c8 (green). Column 2 links r3c2 (pink) and r8c2 (teal). Blue and pink share a box."),
                .text("Blue and pink can't both be 5. So one is wrong, and its partner is right: **green or teal has the 5**."),
                .diagram(move, caption: "r8c8 sees green r1c8 and teal r8c2. It loses the 5."),
                .text("Also: if one color sees both colors of the other chain, it's wrong."),
                .tip("With two colored chains on one digit, find cells from each that see each other. Their partner colors can't both be wrong."),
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
                .text("An **X-Chain** is a chain on one digit: strong, weak, strong and so on. It starts and ends strong. A turbot fish is the shortest one."),
                .diagram(chain, caption: "Only 8s. Columns 2, 8 and 4 are strong links, joined by rows 6 and 9."),
                .text("If r1c2 isn't 8, r6c2 is. Then r6c8 isn't, r9c8 is, r9c4 isn't, r3c4 is. **One end is always 8.**"),
                .diagram(move, caption: "r1c5 and r3c3 see both ends. They lose the 8."),
                .text("Chains can be any length. Build them one link at a time."),
                .tip("For one digit, hop strong, weak, strong. At each strong end, check cells that see both ends."),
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
                .text("An **XY-Chain** runs through two-note cells. Each sees the next and shares a digit with it. It starts and ends on the same digit."),
                .diagram(chain, caption: "r1c1 (1, 5), r1c5 (5, 7), r6c5 (7, 3), r6c8 (3, 1). It starts and ends with 1."),
                .text("If r1c1 isn't 1, it's 5. Then r1c5 is 7, r6c5 is 3, r6c8 is 1. **One end is 1.**"),
                .text("In a two-note cell, if it isn't one digit, it's the other. That's the strong link."),
                .diagram(move, caption: "r1c8 and r6c1 see both ends. They lose the 1."),
                .text("An XY-Wing is the shortest XY-Chain."),
                .tip("Start at a two-note cell. Hop to a cell it sees through a shared digit, leaving by the other digit. Back on your start digit, check cells that see both ends."),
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
                .text("A **WXYZ-Wing** is four cells with four digits. One digit, here 4, matters. Each other digit's cells all see each other."),
                .diagram(wing, caption: "The cells use 1, 2, 3 and 4. The 1s see each other. So do the 2s, and so do the 3s."),
                .text("If no 4 were the 4, the cells would need just 1, 2 and 3, each used once. Three digits can't fill four cells. So **one of the yellow 4s is the 4**."),
                .diagram(move, caption: "r1c3 sees all three 4s, so it can't be 4."),
                .text("Hard to see. Look for a cluster near one box using four digits."),
                .tip("Find four cells, mostly in one box, with four digits. All but one digit must have cells that see each other. Clear that one from cells seeing all its copies."),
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
                .text("Any fish can have a fin. A **finned swordfish** has extra notes in one box by a corner."),
                .diagram(fish, caption: "Rows 1, 5 and 8 would be a swordfish on columns 2, 5 and 8, but for the fin r8c9 (purple)."),
                .text("Same as a finned X-Wing. Clear only cells in a fish column **and** the fin's box."),
                .diagram(move, caption: "r9c8 is in column 8 and the fin's box. Its 9 goes. r3c8 and r6c2 keep theirs."),
                .tip("Find an almost swordfish with extra notes in one box by a corner. Only that box can lose the digit."),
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
                .text("A **sashimi swordfish** is a finned swordfish with a corner missing. The fins take its place."),
                .diagram(fish, caption: "Row 8 has its 9 in column 2 and two fin cells, not in r8c8."),
                .text("If no fin is 9, the swordfish holds. If a fin is 9, the bottom right box has its 9. Either way r9c8 can't be 9."),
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
                .text("A **finned jellyfish** is a jellyfish with a fin. Clear only cells in a fish column and the fin's box."),
                .diagram(fish, caption: "Rows 1, 3, 6 and 9 keep their 8s in columns 1, 4, 6 and 9, plus the fin r9c8."),
                .diagram(move, caption: "r8c9 is in column 9 and the fin's box. r2c9 and r5c1 keep their 8s."),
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
                .text("A **sashimi jellyfish** has a missing corner, here r9c9, covered by fins in its box."),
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
                .text("When a chain comes back to its start, still alternating strong and weak, it's a **nice loop**."),
                .diagram(loop, caption: "Four two-note cells in a loop: r1c1 (1, 2), r1c6 (2, 5), r5c6 (5, 9), r5c1 (9, 1)."),
                .text("Since the loop closes, each weak link acts strong: **exactly one** of its two notes is right."),
                .text("Take the 2 between r1c1 and r1c6. One of them is 2. So the rest of row 1 can't be."),
                .diagram(move, caption: "Each weak link clears its line: 2 from row 1, 5 from column 6, 9 from row 5, 1 from column 1."),
                .text("Any chain that loops back this way works, not just two-note cells."),
                .tip("When a chain loops back still alternating, each weak link clears its row, column or box."),
            ]

        default:
            return nil
        }
    }
}
