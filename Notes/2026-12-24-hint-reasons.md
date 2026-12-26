New:
- When a hint or Guide Me asks you to note a pair, triple or quad, it now shows why. The digits that rule out everything else get a ring and a line to the cells, and the text covers the rest, like a note you crossed out earlier.
- Naked single hints said the row, column and box had every other digit, even when one of those digits had only been crossed out. They now name that digit and give the real reason.
- A naked single's lines stop at its cell. They used to draw an X over the cell the digit goes in.
- Pairs, triples and quads behind a hint are colored whole, with a line to the cells they rule out. Some hints colored only the digit being ruled out, so a triple could look like a pointing pair.
- A note in two of a hint's patterns is split between their colors.
- A hint draws those patterns from your own notes. Some hints showed all of a triple's digits in each of its cells, noted there or not.

Please test:
- Play an Easy 3 or Medium game on hints. When one asks for a pair or a triple, can you see why those cells can't hold anything else?
- When a hint names a pair, triple or quad, do the colored notes match the cells and digits it names?
- Watch for a hint that leaves a digit unexplained, and for lines that are hard to follow on a crowded board.

Internal:
- `BoardReading.explanation(ofCells:)` words what rules out each digit a set of cells can't hold. Naked singles use it, and so do naked and locked subsets still to be noted. Hidden subsets get their reasons in words too, as singles do.
- Two digits confined to the same cells are both named; only the first was.
- `GuidedSolveTests.claimsAreProven` plays games and checks these hints against the reader's reasons.
- `GuideRay.notes` replaces `digits`: the exact notes that make a pattern, so each reason is one ray. A subset's line also reaches cells between its own, from both sides.
- `GuidedSolveTests.raysPointFromTheirCause` checks that rays start from notes on the board, in the cells the words name.
