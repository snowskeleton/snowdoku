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
                .text("X-Chains stay on one digit. XY-Chains use two-note cells. An **alternating inference chain** (AIC) does both. A link is one digit in two cells, or two digits in one cell."),
                .text("Strong link: at least one end is right (a digit with two spots, or a cell with two notes). Weak link: both can't be right (one digit in two cells that see each other, or two digits in one cell). Alternate them, and start and end strong."),
                .diagram(aic, caption: "From r1c1's 5: row 1 (strong), r1c7's 8 (weak, same cell), column 7 (strong), row 6 (weak), r6c3's 5 (strong, a two-note cell)."),
                .text("If r1c1 isn't 5, r1c7 is 5. So r1c7 isn't 8, r6c7 is 8, r6c3 isn't 8, and r6c3 is 5. **One end is 5.**"),
                .diagram(move, caption: "r5c1 and r3c3 see both ends. They lose the 5."),
                .text("If the ends are different digits, one is still right. If the end cells see each other, each loses the other's digit."),
                .tip("Build chains from any strong links, alternating with weak ones. At each strong end, check cells that see both ends."),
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
                .text("A **discontinuous** nice loop comes back to the same cell, but the pattern breaks there. That tells you about that cell."),
                .diagram(loop, caption: "From r2c2's 4, round through column 2, row 6, column 7 and row 2, back to r2c2's 3."),
                .text("Say r2c2 were 4. Then r6c2 is 6, r6c7 isn't 6, r2c7 is, r2c7 isn't 3, so r2c2 is 3. It can't be both, so **r2c2 isn't 4**."),
                .diagram(move, caption: "The 4 goes from r2c2."),
                .text("Other cases: two strong links on the same digit there put it in. Two weak links on the same digit take it out."),
                .tip("Watch for a chain coming back to a cell it used. See what the two links there say."),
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
                .text("A link can be a **group**: two or three cells of a box in one line. It counts as right if the digit is in any of them."),
                .diagram(group, caption: "Only 2s. Row 1 has the 2 only in r1c8 and the orange group (r1c2, r1c3). Column 1 has it only in r8c1 and r2c1."),
                .text("If r8c1 isn't 2, r2c1 is. Then the group isn't. Then r1c8 is. **r8c1 or r1c8 is 2.**"),
                .diagram(move, caption: "r8c8 sees both ends. Its 2 goes."),
                .text("Groups let chains reach places single cells can't."),
                .tip("When a digit's notes in a box line up, treat them as one link."),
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
                .text("A naked pair is **locked**: two cells, two digits. An **almost locked set** (ALS) has one digit too many: N cells, N + 1 digits. Remove any digit and the rest lock."),
                .text("A two-note cell is the smallest ALS."),
                .diagram(als, caption: "Two sets. Blue: r4c8, with 5 and 9. Green: r4c4 and r6c4, with 5, 8 and 9."),

                .heading("A shared digit that links them"),
                .text("Both sets have 5, and all their 5s see each other. So only one set can have the 5."),
                .text("The set without the 5 locks. Both have a 9, and the locked set must use it. So **one set has a 9**."),
                .diagram(move, caption: "r4c6 and r6c9 see every 9 in both sets. They lose the 9."),
                .tip("Find two sets that share a digit whose copies all see each other. If they share another digit, clear it from cells that see all its copies."),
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
                .text("An **ALS-XY-Wing** is an XY-Wing where the parts can be almost locked sets."),
                .diagram(wing, caption: "Pivot r5c5 (1, 2). Blue: r5c1 and r6c2, with 1, 3 and 4. Green: r2c5 (2, 3)."),
                .text("If the pivot is 1, blue can't have 1, so it locks on 3 and 4. Its only 3 is r6c2. If the pivot is 2, r2c5 is 3. **r6c2 or r2c5 is 3.**"),
                .diagram(move, caption: "r6c5 and r2c2 see both. They lose the 3."),
                .tip("Start from a two-note pivot. Find a set on each side, linked by one of its digits, that share a third digit."),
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
                .text("An **ALS chain** links several almost locked sets, one after the other."),
                .diagram(chain, caption: "Blue r1c1 (1, 2). Green r1c5 and r2c6 (2, 6, 7). Pink r8c6 (1, 7)."),
                .text("If r1c1 isn't 1, it's 2. Then green can't have 2, so r1c5 is 6 and r2c6 is 7. Then r8c6 is 1. **r1c1 or r8c6 is 1.**"),
                .diagram(move, caption: "r8c1 and r1c6 see both. They lose the 1."),
                .tip("Link sets through digits whose copies all see each other. If the end sets share a digit, clear it from cells that see all its copies."),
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
                .text("Look where a box meets a row. r1c1 and r1c2 (orange) hold 1, 2, 3 and 4. Two cells can only take two."),
                .diagram(sdc, caption: "The orange cells hold 1 to 4. r1c7 has 1 and 2. r3c3, in the box, has 3 and 4."),
                .text("r1c7 is 1 or 2. r3c3 is 3 or 4. The orange cells can't repeat those, so all four cells use up 1, 2, 3 and 4."),
                .text("So row 1's 1 and 2 are in these cells, and so are the box's 3 and 4."),
                .diagram(move, caption: "1 and 2 go from the rest of row 1. 3 and 4 go from the rest of the box."),
                .text("This is a **Sue de Coq**, named after the player who found it."),
                .tip("Find two or three cells where a box meets a line, with two extra digits. Look for a cell in the line and one in the box that split them."),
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
                .text("A **Franken fish** is a fish where one row or column is a box instead."),
                .diagram(fish, caption: "Only 6s. Row 2 has its 6 only in columns 1 and 3. So does the left box."),
                .text("Row 2 and the box each need a 6, both in columns 1 and 3, not the same one. So each column gets one."),
                .diagram(move, caption: "Those columns are full. Their other 6s go."),
                .text("The houses that need the digit are the **base**. The ones they fill are the **cover**. Every base note must be in a cover, with as many covers as bases."),
                .tip("Find a line and a box that don't overlap, whose notes for a digit fit in the same two lines."),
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
                .text("Pick a cell. Try each note and follow it. If every choice leads to the same result, it's true. That's a **forcing chain**."),
                .text("It isn't guessing. You follow each choice just far enough to see where they agree."),
                .diagram(fc, caption: "r5c5 is 2 or 7. Blue follows 2, green follows 7."),
                .text("If r5c5 is 2, r5c9 is 4, so r9c9 isn't 4."),
                .text("If r5c5 is 7, r2c5 is 3, r2c9 is 4, so again r9c9 isn't 4."),
                .diagram(move, caption: "Both rule out r9c9's 4. It goes."),
                .text("Each step is simple. The hint shows the chain for each choice."),
                .tip("Pick a cell with two or three notes. Follow each a few steps. Anything that happens in every branch is safe."),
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
                .text("You can also try every spot a digit has in a row, column or box. One of them is right."),
                .diagram(fc, caption: "Row 3 has the 8 only in r3c2 and r3c7. Blue follows r3c2, green r3c7."),
                .text("If r3c2 is 8, r6c2 is 5, so r6c7 isn't 5. If r3c7 is 8, r8c7 is 5, so again r6c7 isn't 5."),
                .diagram(move, caption: "Either way r6c7 loses the 5."),
                .text("This short one is also a W-Wing. Forcing chains matter when the branches are long."),
                .tip("Pick a line or box where a digit has two or three spots. Follow each."),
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
                .text("Or assume a note is right and follow it. If something breaks, like a cell with no notes, the note was wrong."),
                .diagram(fc, caption: "Say r1c1 is 5."),
                .text("Then r1c6 is 2, so r4c6 isn't 2. And r4c1 is 8, so r4c6 isn't 8. But r4c6 only had 2 and 8. Nothing's left."),
                .text("That can't happen, so **r1c1 isn't 5**."),
                .diagram(done, caption: "r1c1 loses the 5. It's 9."),
                .text("It works the other way too: if a note being wrong breaks something, the note is right."),
                .tip("Try a note in a busy area. Watch for a cell with no notes, or a digit with nowhere to go."),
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
                .text("A **forcing net** is a forcing chain that branches. Some steps need several branches at once."),
                .diagram(net, caption: "Say r1c1 is 3. Three branches spread out (blue, green, pink)."),
                .text("Row 1: r1c5 is 1, so r5c5 isn't 1. Column 1: r5c1 is 4, so r5c5 isn't 4. Box: r2c3 is 7, r8c3 is 9, r8c5 is 6, so r5c5 isn't 6."),
                .text("Together they empty r5c5. So **r1c1 isn't 3**. It's 8."),
                .text("A net may also use simple moves along the way. It's the last step before guessing."),
                .tip("Hard to find by eye. Use it when nothing else works."),
            ]

        default:
            return nil
        }
    }
}
