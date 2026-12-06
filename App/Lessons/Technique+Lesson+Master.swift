import SudokuCore

/// Parts 6 and 7 of the campaign: alternating inference chains, almost locked sets, Sue de Coq,
/// Franken fish, and forcing chains and nets.
extension Technique {
    var masterLesson: [LessonBlock]? {
        typealias D = LessonDiagram
        switch self {
        case .aic:
            var aic = D.board()
            aic.note("r1c7=58 r6c3=58 r6c7=28")
            aic.mark("r1c1=5", .key)
            aic.mark("r6c3=5", .key)
            aic.chain("r1c1=5", "r1c7=5", "r1c7=8", "r6c7=8", "r6c3=8", "r6c3=5")
            aic.cands(5, "r5c1 r3c3 r8c8")
            var move = aic
            move.remove("r5c1=5 r3c3=5")
            return [
                .heading("Mixing both kinds of link"),
                .text("X-Chains stay on one digit and hop between cells. XY-Chains hop between two-note cells. An **alternating inference chain** (AIC) does both: each link is either one digit between two cells, or two digits inside one cell."),
                .text("The rules don't change. A strong link means at least one end is true: a digit with two spots in a house, or a cell with just two notes. A weak link means they can't both be true: the same digit in two cells that see each other, or two digits in the same cell. The chain alternates strong and weak, and starts and ends strong."),
                .diagram(aic, caption: "From r1c1's 5: row 1 (strong), into r1c7's 8 (weak, same cell), column 7 (strong), row 6 (weak), into r6c3's 5 (strong, a two-note cell)."),
                .text("If r1c1 isn't 5, r1c7 is 5, so r1c7 isn't 8, so r6c7 is 8, so r6c3 isn't 8, so r6c3 is 5. **One of the two ends is a 5.**"),
                .diagram(move, caption: "Cells seeing both ends lose the 5: r5c1 and r3c3."),
                .text("When the two ends are different digits, the chain still says one of them is true. If the two end cells see each other, each one can lose the other's digit."),
                .tip("Build chains from whatever strong links you can find, one digit or one cell at a time, alternating with weak links. Stop at each strong end and check the cells that see both ends."),
            ]

        case .discontinuousNiceLoop:
            var loop = D.board()
            loop.note("r2c2=349 r2c7=36 r6c2=46 r6c7=68")
            loop.tint("r2c2", .pattern)
            loop.chain("r2c2=4", "r6c2=4", "r6c2=6", "r6c7=6", "r2c7=6", "r2c7=3", "r2c2=3", firstStrong: false)
            var move = loop
            move.remove("r2c2=4")
            return [
                .heading("A loop that doesn't close"),
                .text("A nice loop comes back to its start with the links still alternating. A **discontinuous** nice loop comes back to the same cell, but the alternation breaks there. That break tells you something about that one cell."),
                .diagram(loop, caption: "A chain from r2c2's 4, round through column 2, row 6, column 7, and row 2, back to r2c2's 3."),
                .text("Suppose r2c2 were 4. Then r6c2 isn't 4, so it's 6. Then r6c7 isn't 6, so r2c7 is (column 7 has two spots). Then r2c7 isn't 3, so r2c2 is (row 2 has two spots). But we started with r2c2 being 4. It can't be both, so **r2c2 isn't 4**."),
                .diagram(move, caption: "The 4 goes from r2c2."),
                .text("The other kinds: if both links at the cell are strong on the same digit, that digit goes in. If both are weak on the same digit, it goes."),
                .tip("While following a chain, watch for it coming back to a cell it already used. Check what the two links touching that cell say."),
            ]

        case .groupedAIC:
            var group = D.board()
            group.mark("r8c1=2 r2c1=2 r1c8=2", .key)
            group.mark("r1c2=2 r1c3=2", .other)
            group.tint("r1c2 r1c3", .pattern)
            group.link("r8c1=2", "r2c1=2")
            group.link("r2c1=2", "r1c2=2", strong: false)
            group.link("r1c3=2", "r1c8=2")
            group.cands(2, "r8c8 r5c5 r6c9")
            var move = group
            move.remove("r8c8=2")
            return [
                .heading("Groups as links"),
                .text("A chain link doesn't have to be one cell. Two or three cells of a box that lie on the same line can act as one **group**: the group is true if the digit is in any of its cells."),
                .diagram(group, caption: "Only the 2s. Row 1 has the 2 only in r1c8 and in the orange group, r1c2 and r1c3. Column 1 has it only in r8c1 and r2c1."),
                .text("If r8c1 isn't 2, r2c1 is (column 1). Then nothing else in its box is 2, so the group isn't. Then r1c8 is (row 1). **r8c1 or r1c8 is a 2.**"),
                .diagram(move, caption: "r8c8 sees both ends, so its 2 goes."),
                .text("Groups let chains use pointing-style links, which reach places single-cell chains can't."),
                .tip("When a digit's notes in a box line up, treat them as one node. Row 1's three segments are a strong link whenever only two of them hold the digit."),
            ]

        case .alsXZ:
            var als = D.board()
            als.note("r4c8=59 r4c4=58 r6c4=89 r4c6=39 r6c9=19")
            als.tint("r4c8", .house2)
            als.tint("r4c4 r6c4", .house3)
            als.mark("r4c8=5 r4c4=5", .other)
            als.mark("r4c8=9 r6c4=9", .key)
            var move = als
            move.remove("r4c6=9 r6c9=9")
            return [
                .heading("Almost locked"),
                .text("A naked pair is two cells with two digits: they're **locked**, every digit has to be used. An **almost locked set** (ALS) is a group of cells in one house with one digit too many: N cells, N + 1 digits. Take away any one digit, and the rest lock."),
                .text("A single two-note cell is the smallest ALS: one cell, two digits."),
                .diagram(als, caption: "Two almost locked sets. Blue: r4c8 alone, with 5 and 9. Green: r4c4 and r6c4 in column 4, with 5, 8, and 9."),

                .heading("A shared digit that links them"),
                .text("The 5 is in both sets, and every 5 in one sees every 5 in the other (they're all in row 4). So at most one of the sets can have the 5. That's a **restricted common** digit."),
                .text("Whichever set doesn't get the 5 loses a digit and locks. Both sets also have a 9. The set that locks has to use its 9. So **one of the sets puts a 9 in one of its cells**."),
                .diagram(move, caption: "Cells seeing every 9 of both sets, r4c8 and r6c4, lose the 9: r4c6 and r6c9."),
                .tip("Look for two almost locked sets that share a digit whose copies all see each other. Then look for a second digit in both, and clear it from cells that see all of its copies."),
            ]

        case .alsXYWing:
            var wing = D.board()
            wing.note("r5c5=12 r5c1=14 r6c2=34 r2c5=23 r6c5=36 r2c2=39")
            wing.tint("r5c5", .pattern)
            wing.tint("r5c1 r6c2", .house2)
            wing.tint("r2c5", .house3)
            wing.mark("r6c2=3 r2c5=3", .key)
            var move = wing
            move.remove("r6c5=3 r2c2=3")
            return [
                .heading("An XY-Wing of sets"),
                .text("An **ALS-XY-Wing** is an XY-Wing where the pivot and pincers can be almost locked sets instead of single cells."),
                .diagram(wing, caption: "Pivot r5c5 (1, 2). Blue set: r5c1 and r6c2 in the left box, with 1, 3, and 4. Green: r2c5 (2, 3)."),
                .text("The pivot is 1 or 2. If it's 1, the blue set can't have the 1 (r5c1 is in its row), so it locks on 3 and 4, and its only 3 is r6c2. If the pivot is 2, r2c5 can't be 2, so it's 3. **Either r6c2 or r2c5 is a 3.**"),
                .diagram(move, caption: "Cells seeing both, r6c5 and r2c2, lose the 3."),
                .tip("Start from a pivot with two digits. Look for an almost locked set on each side that it links to by one of those digits, with a common third digit."),
            ]

        case .alsChain:
            var chain = D.board()
            chain.note("r1c1=12 r1c5=26 r2c6=67 r8c6=17 r8c1=15 r1c6=14")
            chain.tint("r1c1", .house2)
            chain.tint("r1c5 r2c6", .house3)
            chain.tint("r8c6", .colorC)
            chain.mark("r1c1=1 r8c6=1", .key)
            var move = chain
            move.remove("r8c1=1 r1c6=1")
            return [
                .heading("Sets in a row"),
                .text("An **ALS chain** joins several almost locked sets, each linked to the next by a restricted common digit, and carries the logic from one end to the other."),
                .diagram(chain, caption: "Blue r1c1 (1, 2). Green r1c5 and r2c6 in the top middle box (2, 6, 7). Pink r8c6 (1, 7)."),
                .text("If r1c1 isn't 1, it's 2. Then the green set can't have a 2 (r1c5 shares row 1), so it locks on 6 and 7: r1c5 is 6 and r2c6 is 7. Then r8c6 can't be 7, so it's 1. **r1c1 or r8c6 is a 1.**"),
                .diagram(move, caption: "Cells seeing both, r8c1 and r1c6, lose the 1."),
                .tip("Link almost locked sets one after another through digits whose copies all see each other. If the two end sets share another digit, clear it from cells that see all of its copies."),
            ]

        case .sueDeCoq:
            var sdc = D.board(rows: 1...3)
            sdc.note("r1c1=13 r1c2=24 r1c7=12 r3c3=34 r1c5=15 r1c9=28 r2c2=39 r3c1=46")
            sdc.tint("r1c1 r1c2", .pattern)
            sdc.tint("r1c7", .house2)
            sdc.tint("r3c3", .house3)
            var move = sdc
            move.remove("r1c5=1 r1c9=2 r2c2=3 r3c1=4")
            return [
                .heading("Where a box and a line cross"),
                .text("Look at the cells where a box meets a row. Here, r1c1 and r1c2 (orange) hold four digits between them: 1, 2, 3, and 4. Two cells can only take two of them."),
                .diagram(sdc, caption: "The orange cells hold 1 to 4. r1c7, further along row 1, has 1 and 2. r3c3, in the same box, has 3 and 4."),
                .text("r1c7 will be 1 or 2. r3c3 will be 3 or 4. The orange cells can't repeat either of those (one shares their row, the other their box), which leaves exactly two digits for the two orange cells. So all four cells together use up 1, 2, 3, and 4."),
                .text("That means both of row 1's 1 and 2 are in the orange cells or r1c7, and both of the box's 3 and 4 are in the orange cells or r3c3."),
                .diagram(move, caption: "1 and 2 go from the rest of row 1; 3 and 4 from the rest of the box."),
                .text("This is a **Sue de Coq**, named after the player who first described it."),
                .tip("Find two or three cells where a box and a line cross that hold two more digits than cells. Look for a cell in the line and one in the box that split those extra digits between them."),
            ]

        case .frankenFish:
            var fish = D.board()
            fish.tint(D.house("r2"), .house)
            fish.tint(D.house("b4"), .house)
            fish.mark("r2c1=6 r2c3=6 r4c3=6 r5c3=6 r6c1=6", .key)
            fish.cands(6, "r8c1 r9c3 r3c3 r7c6 r4c8")
            var move = fish
            move.tints = [:]
            move.tint(D.house("c1"), .house2)
            move.tint(D.house("c3"), .house2)
            move.remove("r8c1=6 r9c3=6 r3c3=6")
            return [
                .heading("A fish with a box in it"),
                .text("An X-Wing uses two rows and two columns. A **Franken fish** lets one of those houses be a box."),
                .diagram(fish, caption: "Only the 6s. Row 2 has its 6 only in columns 1 and 3. So does the left box (rows 4 to 6)."),
                .text("Row 2 and the box each need a 6, and they don't overlap. Both can only use columns 1 and 3, and they can't both use the same column. So they put one 6 in column 1 and one in column 3."),
                .diagram(move, caption: "Those two columns are full up: their other 6s go."),
                .text("The houses that need the digit (here row 2 and the box) are the fish's **base**. The houses it fills (columns 1 and 3) are its **cover**. A fish works whenever every base note is in a cover house and there are as many covers as bases."),
                .tip("Look for a row or column and a box, not overlapping, whose notes for a digit fit into the same two lines."),
            ]

        case .cellForcingChain:
            var fc = D.board()
            fc.note("r5c5=27 r5c9=24 r2c5=37 r2c9=34 r9c9=48")
            fc.tint("r5c5", .pattern)
            fc.mark("r5c5=2 r5c9=4", .a)
            fc.mark("r5c5=7 r2c5=3 r2c9=4", .b)
            fc.link("r5c5=2", "r5c9=2", strong: false)
            fc.link("r5c9=2", "r5c9=4")
            fc.link("r5c9=4", "r9c9=4", strong: false)
            fc.link("r5c5=7", "r2c5=7", strong: false)
            fc.link("r2c5=7", "r2c5=3")
            fc.link("r2c5=3", "r2c9=3", strong: false)
            fc.link("r2c9=3", "r2c9=4")
            fc.link("r2c9=4", "r9c9=4", strong: false)
            var move = fc
            move.remove("r9c9=4")
            return [
                .heading("Try every option"),
                .text("The hardest puzzles need a different approach: pick a cell, try each of its notes in turn, and follow what each one forces. If every option leads to the same result, that result is true, whatever the cell turns out to be. That's a **forcing chain**."),
                .text("It isn't guessing. You never commit to an option; you just follow each one far enough to see where they agree."),
                .diagram(fc, caption: "r5c5 is 2 or 7. Blue follows the 2, green follows the 7."),
                .text("If r5c5 is 2, then r5c9 isn't 2, so it's 4, so r9c9 isn't 4."),
                .text("If r5c5 is 7, then r2c5 isn't 7, so it's 3. Then r2c9 isn't 3, so it's 4, so again r9c9 isn't 4."),
                .diagram(move, caption: "Both options rule out r9c9's 4, so it goes."),
                .text("Each step is something simple: a placed digit rules out its peers, and a ruled-out note forces the other end of a strong link. The hint shows the chain for each option."),
                .tip("Pick a cell with only two or three notes. Follow each one a few steps and compare: a digit placed or removed in every branch is safe."),
            ]

        case .unitForcingChain:
            var fc = D.board()
            fc.tint(D.house("r3"), .house)
            fc.note("r6c2=58 r8c7=58 r6c7=59")
            fc.mark("r3c2=8 r6c2=5", .a)
            fc.mark("r3c7=8 r8c7=5", .b)
            fc.link("r3c2=8", "r6c2=8", strong: false)
            fc.link("r6c2=8", "r6c2=5")
            fc.link("r6c2=5", "r6c7=5", strong: false)
            fc.link("r3c7=8", "r8c7=8", strong: false)
            fc.link("r8c7=8", "r8c7=5")
            fc.link("r8c7=5", "r6c7=5", strong: false)
            var move = fc
            move.remove("r6c7=5")
            return [
                .heading("Every place a digit can go"),
                .text("Instead of a cell's notes, you can try every spot a digit has in a house. The house needs the digit somewhere, so one of the options is true."),
                .diagram(fc, caption: "Row 3 has the 8 only in r3c2 and r3c7. Blue follows r3c2, green follows r3c7."),
                .text("If the 8 is in r3c2, r6c2 isn't 8, so it's 5, so r6c7 isn't 5. If it's in r3c7, r8c7 isn't 8, so it's 5, and again r6c7 isn't 5."),
                .diagram(move, caption: "Either way r6c7 loses the 5."),
                .text("A short one like this is also a W-Wing. Forcing chains matter when the branches are long and wind through many cells, but the reasoning is the same."),
                .tip("Pick a house where a digit has only two or three spots, and follow each one."),
            ]

        case .forcingContradiction:
            var fc = D.board()
            fc.note("r1c1=59 r1c6=25 r4c1=58 r4c6=28")
            fc.tint("r1c1", .pattern)
            fc.mark("r1c1=5", .key)
            fc.mark("r1c6=2", .a)
            fc.mark("r4c1=8", .b)
            fc.mark("r4c6=28", .removed)
            fc.link("r1c1=5", "r1c6=5", strong: false)
            fc.link("r1c6=5", "r1c6=2")
            fc.link("r1c6=2", "r4c6=2", strong: false)
            fc.link("r1c1=5", "r4c1=5", strong: false)
            fc.link("r4c1=5", "r4c1=8")
            fc.link("r4c1=8", "r4c6=8", strong: false)
            var done = D.board()
            done.note("r1c1=59 r1c6=25 r4c1=58 r4c6=28")
            done.remove("r1c1=5")
            done = done.applied()
            return [
                .heading("Follow it until it breaks"),
                .text("Another way to use chains: assume a note is true, follow what it forces, and see whether something impossible happens, like a cell left with no notes, or a digit with nowhere to go in a house. If it does, the assumption was wrong, and the note can go."),
                .diagram(fc, caption: "Suppose r1c1 is 5."),
                .text("Then r1c6 isn't 5, so it's 2, so r4c6 isn't 2. And r4c1 isn't 5, so it's 8, so r4c6 isn't 8 either. But r4c6 only had 2 and 8. It's left with nothing."),
                .text("That can't happen in a real solution, so **r1c1 isn't 5**."),
                .diagram(done, caption: "r1c1 loses the 5, which leaves 9."),
                .text("It works the other way too: if assuming a note is false leads to an impossibility, the note must be true. This is reasoning by contradiction. It's a step above guessing because you follow the logic all the way through before deciding anything."),
                .tip("Try a note in a crowded area and follow it a few steps. Watch for a cell running out of notes or a house running out of places for a digit."),
            ]

        case .forcingNet:
            var net = D.board()
            net.note("r1c1=38 r1c5=13 r5c1=34 r2c3=37 r8c3=79 r8c5=69 r5c5=146")
            net.tint("r1c1", .pattern)
            net.mark("r1c1=3", .key)
            net.mark("r1c5=1", .a)
            net.mark("r5c1=4", .b)
            net.mark("r2c3=7 r8c3=9 r8c5=6", .c)
            net.mark("r5c5=146", .removed)
            net.link("r1c1=3", "r1c5=3", strong: false)
            net.link("r1c5=3", "r1c5=1")
            net.link("r1c5=1", "r5c5=1", strong: false)
            net.link("r1c1=3", "r5c1=3", strong: false)
            net.link("r5c1=3", "r5c1=4")
            net.link("r5c1=4", "r5c5=4", strong: false)
            net.link("r1c1=3", "r2c3=3", strong: false)
            net.link("r2c3=7", "r8c3=7", strong: false)
            net.link("r8c3=9", "r8c5=9", strong: false)
            net.link("r8c5=6", "r5c5=6", strong: false)
            return [
                .heading("Chains that branch"),
                .text("A forcing chain follows one line of consequences. A **forcing net** lets the consequences branch, and some steps need several branches at once. A cell whose last note disappears only after three different chains each removed one is the typical case."),
                .diagram(net, caption: "Suppose r1c1 is 3. Three branches spread out from it (blue, green, pink)."),
                .text("Along row 1: r1c5 isn't 3, so it's 1, so r5c5 isn't 1. Down column 1: r5c1 isn't 3, so it's 4, so r5c5 isn't 4. Through the box: r2c3 isn't 3, so it's 7, so r8c3 isn't 7, so it's 9, so r8c5 isn't 9, so it's 6, so r5c5 isn't 6."),
                .text("No single branch empties r5c5. All three together do. So the assumption was wrong: **r1c1 isn't 3**, and it's 8."),
                .text("When even that isn't enough, a net may use simple techniques (locked candidates, naked pairs) along the way. It's the last logical resort before trial and error, and almost every puzzle that resists everything else gives way to it."),
                .tip("Forcing nets are hard to find by eye. Use them when nothing else works: assume a note in a crowded area, follow every branch at once, and look for a cell or house that runs out of options."),
            ]

        default:
            return nil
        }
    }
}
