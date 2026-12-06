import SudokuCore

extension Technique {
    /// The long-form explanation on a technique's page: what the pattern is, why it works and
    /// how to spot it. Paragraphs, with inline Markdown. A real example from the drill bank is
    /// shown underneath, so the text can stay general.
    var guide: [String] {
        switch self {
        // MARK: Singles
        case .fullHouse:
            [
                "Each row, column and box has 1 to 9 once. If one has a single gap, the gap gets the missing digit.",
                "**How to spot it:** find a row, column or box with one gap. Count 1 to 9 to see what's missing.",
            ]
        case .hiddenSingleBox:
            [
                "Pick a digit and a box without it. Each copy of the digit blocks its row and column. If only one cell is left in the box, the digit goes there.",
                "It's **hidden** because the cell may still look open. It's the box that has one spot for the digit.",
                "**How to spot it:** take one digit at a time. Cross off what its copies block in each box. Start with digits you see a lot.",
            ]
        case .hiddenSingleLine:
            [
                "Same idea in a row or column. The digit fits in only one cell, because the other gaps see it in their column or box.",
                "Lines are harder, because the blockers are spread across three boxes.",
                "**How to spot it:** pick a nearly full row or column. For each missing digit, check which gaps it fits.",
            ]
        case .nakedSingle:
            [
                "Look at one cell. Its row, column and box already have 8 different digits. Only one is left.",
                "With notes, it's a cell with one note.",
                "**How to spot it:** try cells where a busy row, column and box meet.",
            ]

        // MARK: Intersections
        case .pointing:
            [
                "In a box, a digit's notes all sit in one row or column. The box's copy will be in that line.",
                "So the rest of the line can't have it. Remove it there.",
                "**How to spot it:** in a box, find a digit whose notes line up. Follow that line out of the box.",
            ]
        case .claiming:
            [
                "The mirror of pointing. In a row or column, a digit's notes all sit in one box. The line's copy will be in that box.",
                "So the rest of the box can't have it.",
                "**How to spot it:** in a row or column, see if a digit's notes all sit in one box.",
            ]

        // MARK: Subsets
        case .lockedPair:
            [
                "Two cells that share a box *and* a line, with the same two notes, say 3 and 7. Those digits are taken in both.",
                "Remove 3 and 7 from the rest of the box and the line.",
                "**How to spot it:** in each box, look for two cells in a line with the same two notes.",
            ]
        case .lockedTriple:
            [
                "Three cells where a box meets a line, using only three digits between them.",
                "Those digits leave the rest of the box and the line.",
                "**How to spot it:** find three empty cells in a line inside a box, with only three digits.",
            ]
        case .nakedPair:
            [
                "Two cells in a row, column or box with the same two notes, say 3 and 7. One is 3, one is 7.",
                "No other cell there can be 3 or 7.",
                "**How to spot it:** look for two cells with the same two notes and nothing else.",
            ]
        case .hiddenPair:
            [
                "Two digits that fit only in the same two cells. Those cells must be those two digits.",
                "Their other notes can go.",
                "**How to spot it:** for each missing digit, count where it fits. Two digits with the same two cells are a pair.",
            ]
        case .nakedTriple:
            [
                "Three cells whose notes together are just three digits. A cell doesn't need all three.",
                "Those digits leave the rest of the row, column or box.",
                "**How to spot it:** find three cells with two or three notes, all from the same three digits.",
            ]
        case .hiddenTriple:
            [
                "Three digits that fit only in the same three cells. Those cells' other notes go.",
                "**How to spot it:** list where each missing digit fits. Three digits sharing three cells are a triple.",
            ]
        case .nakedQuad:
            [
                "Four cells whose notes together are just four digits. Those digits leave the rest.",
                "**How to spot it:** in a row with many gaps, look for four cells using four digits. The other cells may be easier to see.",
            ]
        case .hiddenQuad:
            [
                "Four digits that fit only in the same four cells. Those cells' other notes go.",
                "**How to spot it:** the rest of the row is often a naked group. Look for whichever is smaller.",
            ]

        // MARK: Fish
        case .xWing:
            [
                "Two rows where a digit has just two spots, in the same two columns. The four cells form a rectangle.",
                "Each row puts its digit in one of the columns, one per column. So the rest of both columns can't have it.",
                "It works with rows and columns swapped too.",
                "**How to spot it:** pick a digit, find rows with two spots, and see if two of them line up.",
            ]
        case .swordfish:
            [
                "An X-Wing with three rows and three columns. The rows' spots for a digit all fit in three columns.",
                "The rows fill those columns with the digit, so it leaves the rest of them. A row doesn't need all three columns.",
                "**How to spot it:** find three rows whose spots fit in three columns. Then try columns.",
            ]
        case .jellyfish:
            [
                "An X-Wing with four rows and four columns. The digit leaves the rest of those columns.",
                "Jellyfish are rare. A smaller fish or a chain usually comes first.",
            ]
        case .finnedXWing, .finnedSwordfish, .finnedJellyfish:
            [
                "Almost a \(fishName), but with an extra note or two, the **fin**, in one box.",
                "If the fin is wrong, the fish works. If the fin is right, its box is covered. Clear only cells that both rule out: in a fish line *and* the fin's box.",
                "**How to spot it:** find an almost \(fishName) with extra notes in one box, by a corner.",
            ]
        case .sashimiXWing, .sashimiSwordfish, .sashimiJellyfish:
            [
                "A finned \(fishName) with a corner missing. The fin in that box stands in for it.",
                "Same idea as a finned fish: clear only cells the \(fishName) clears *and* that see every fin.",
                "**How to spot it:** a line with the digit in one corner, plus a cell or two in the missing corner's box.",
            ]

        // MARK: Single-digit patterns
        case .skyscraper:
            [
                "Two strong links on one digit, in two columns (or rows). One end of each shares a row.",
                "Only one of those ends can be the digit, so one of the other ends is. A cell that sees both other ends loses it.",
                "**How to spot it:** find two columns with two spots each, one end lined up.",
            ]
        case .twoStringKite:
            [
                "A strong link in a row and one in a column, on one digit. One end of each shares a box.",
                "Those two ends can't both be it, so one of the far ends is. The cell that sees both far ends loses it.",
                "**How to spot it:** find a row and a column with two spots each, meeting in a box.",
            ]
        case .turbotFish:
            [
                "Strong link, weak link, strong link, all on one digit. One of the two outer ends is the digit.",
                "Cells that see both outer ends lose it. Skyscrapers and kites are kinds of turbot fish.",
                "**How to spot it:** find two strong links whose ends see each other.",
            ]
        case .emptyRectangle:
            [
                "In a box, a digit's notes all sit on one row and one column. The box's copy is on one of them.",
                "Add a strong link outside the box that lines up with one arm. The cell where the other arm meets the link's far end loses the digit.",
                "**How to spot it:** find a box where a digit makes a cross or an L.",
            ]

        // MARK: Wings
        case .xyWing:
            [
                "Three two-note cells. The pivot has XY. It sees XZ and YZ.",
                "Whatever the pivot is, one of the other two is Z. Cells that see both lose Z.",
                "**How to spot it:** find a two-note cell. Look for two cells it sees that share one digit each with it and the same other digit.",
            ]
        case .xyzWing:
            [
                "An XY-Wing whose pivot also has Z.",
                "One of the three cells is Z, so a cell must see all three to lose it. Those cells are in the pivot's box.",
            ]
        case .wWing:
            [
                "Two far apart cells with the same two notes, say X and Y.",
                "A strong link on X has one end seeing each cell. So they can't both be X, and one is Y. Cells that see both lose Y.",
                "**How to spot it:** find matching two-note cells, then a strong link between them.",
            ]
        case .wxyzWing:
            [
                "Four cells with four digits. Every digit but one has cells that all see each other.",
                "Three digits can't fill four cells, so one of the cells has the last digit. Cells that see all its copies lose it.",
            ]

        // MARK: Uniqueness
        case .uniqueRectangle1:
            [
                "A real puzzle has one answer. Four cells at the corners of a rectangle, in two boxes, can't all be the same two digits, or they could swap. That's the **deadly pattern**.",
                "If three corners have just the same two notes, the fourth can't be either one.",
                "**How to spot it:** find three corners with the same pair, in two boxes.",
            ]
        case .uniqueRectangle2:
            [
                "Two corners are plain. The other two, side by side, add the same extra digit.",
                "One of them must be the extra digit. Cells that see both lose it.",
            ]
        case .uniqueRectangle3:
            [
                "The two corners with extras, the **roof**, have different extras. One of them must take an extra.",
                "So the roof acts like one cell with those extras. It can form a naked pair or group with other cells.",
            ]
        case .uniqueRectangle4:
            [
                "One rectangle digit fits only in the two roof cells in their row, column or box.",
                "One of them is that digit. So neither can be the other rectangle digit.",
            ]
        case .uniqueRectangle5:
            [
                "Like type 2, but the extras are on opposite corners, or on three corners.",
                "One of them is the extra digit. Cells that see all of them lose it.",
            ]
        case .uniqueRectangle6:
            [
                "Plain corners are opposite, and one digit fits only in the corners of both rows.",
                "That digit goes on one diagonal. The other diagonal would make the deadly pattern, so it goes on the plain one.",
            ]
        case .hiddenRectangle:
            [
                "A rectangle with one plain corner, held together by strong links.",
                "At the opposite corner, one digit has strong links in its row and column. Then that corner can't be the other digit.",
            ]
        case .uniqueRectangleMissing:
            [
                "A rectangle still counts when a corner lost a digit to an earlier move. The swap would still work.",
                "It doesn't count if a given blocks that digit.",
            ]
        case .avoidableRectangle:
            [
                "Same idea as a unique rectangle, but with digits you placed. Your digits could swap; givens can't.",
                "If three corners are your digits, the fourth can't make the pattern.",
            ]
        case .avoidableRectangle2:
            [
                "Two corners are your digits. The open corners across have the swap digit plus the same extra.",
                "One of them must be the extra. Cells that see both lose it.",
            ]
        case .bugPlusOne:
            [
                "If every cell had two notes, each note showing twice per row, column and box, the puzzle would have two answers.",
                "So when every cell has two notes but one has three, that cell takes the digit that shows up three times in its row.",
                "**How to spot it:** late in a hard puzzle, almost every cell has two notes.",
            ]

        // MARK: Coloring
        case .simpleColoring:
            [
                "Color a digit's strong links blue and green, switching at each link. One color is right everywhere.",
                "A cell that sees both colors can't have the digit.",
                "**How to spot it:** follow strong links on one digit and color as you go.",
            ]
        case .colorWrap:
            [
                "Color a digit's strong links. If two cells of one color share a row, column or box, that color is wrong.",
                "Every cell of the other color gets the digit.",
            ]
        case .multiColoring:
            [
                "A digit can have two separate colored chains.",
                "If a color of one sees a color of the other, they can't both be right. So one of their partners is right. Cells that see both partners lose the digit.",
            ]

        // MARK: Chains
        case .remotePair:
            [
                "A chain of cells with the same two notes, each seeing the next. Color them in turn.",
                "Each color is one digit. A cell that sees both colors loses both digits.",
            ]
        case .xChain:
            [
                "A chain on one digit: strong, weak, strong and so on, starting and ending strong.",
                "One end is the digit. Cells that see both ends lose it.",
            ]
        case .xyChain:
            [
                "A chain of two-note cells, each seeing the next and sharing a digit. It starts and ends on the same digit.",
                "One end is that digit. Cells that see both ends lose it.",
            ]
        case .niceLoop:
            [
                "A chain that loops back to its start, still alternating.",
                "Each weak link acts strong: one of its notes is right. So the rest of its row, column or box loses that digit.",
            ]
        case .discontinuousNiceLoop:
            [
                "A loop that comes back to the same cell, but the pattern breaks there.",
                "Two strong links on one digit put it in. Two weak links take it out. A strong and a weak on different digits tell you the cell is one of them.",
            ]
        case .aic:
            [
                "A chain that mixes links on one digit with links inside a cell.",
                "It starts and ends strong. One end is right, so cells that see both ends lose the digit.",
            ]
        case .groupedAIC:
            [
                "A chain where a link can be a group: two or three cells in a line inside a box.",
                "Groups let the chain reach further.",
            ]

        // MARK: Exotic fish
        case .frankenFish:
            [
                "A fish where some rows or columns are boxes instead.",
                "Same idea as an X-Wing: the base needs the digit, and can only put it in the cover, filling it up.",
            ]
        case .mutantFish:
            [
                "The most general fish: rows, columns and boxes mixed freely. Each base note is in a cover, with as many covers as bases. The cover's other notes go.",
            ]
        case .krakenFish:
            [
                "A finned fish whose fins aren't in one box. For each fin, follow a chain from \"this fin is right\" and show it removes the target too.",
                "No fin right: the fish removes it. A fin right: its chain does. Either way it goes.",
            ]

        // MARK: Almost locked sets
        case .sueDeCoq:
            [
                "Two or three cells where a box meets a line. Their digits split between a cell in the line and a cell in the box.",
                "Then the line's digits leave the rest of the line, and the box's digits leave the rest of the box.",
            ]
        case .alsXZ:
            [
                "An **almost locked set** (ALS) is N cells with N+1 digits. Remove one digit and the rest lock.",
                "Two sets share a digit X whose copies all see each other, so only one has X. The other locks. If both have Z, one of them has a Z. Cells that see every Z in both lose it.",
            ]
        case .alsXYWing:
            [
                "An XY-Wing made of almost locked sets. A pivot links to two wings, both with Z.",
                "One wing ends up with Z. Cells that see every Z in both lose it.",
            ]
        case .alsChain:
            [
                "A chain of almost locked sets, each linked to the next.",
                "If the end sets share Z, one of them has it. Cells that see all those Zs lose it.",
            ]
        case .deathBlossom:
            [
                "A **stem** cell, with a set (**petal**) for each of its notes. Each petal has a digit Z.",
                "Whatever the stem is, one petal locks and has Z. Cells that see every Z lose it.",
            ]

        // MARK: Forcing
        case .cellForcingChain:
            [
                "Try each note in a cell and follow what it forces.",
                "If every choice leads to the same result, it's true. The hint shows the chain for each.",
            ]
        case .unitForcingChain:
            [
                "Try each spot for a digit in a row, column or box. One of them is right.",
                "If every spot leads to the same result, it's true.",
            ]
        case .forcingContradiction:
            [
                "Assume a note is right and follow it. If something breaks (a cell with no notes, a digit with nowhere to go), the note is wrong.",
                "It works the other way too: if a note being wrong breaks something, it's right.",
            ]
        case .forcingNet:
            [
                "A forcing chain that branches. Some steps need several branches at once. The hint lists the cells each branch fills.",
                "It may use simple moves along the way. It's the last step before guessing.",
            ]

        case .bruteForce:
            ["No technique works here, so a cell is shown from the answer."]
        }
    }

    /// "X-Wing", "Swordfish" or "Jellyfish": the basic fish under a finned or sashimi one.
    private var fishName: String {
        switch self {
        case .finnedXWing, .sashimiXWing: "X-Wing"
        case .finnedSwordfish, .sashimiSwordfish: "Swordfish"
        default: "Jellyfish"
        }
    }
}
