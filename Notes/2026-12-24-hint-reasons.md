New:
- When a hint or Guide Me asks you to note a pair, triple or quad, it now shows why. The digits that rule out everything else get a ring and a line to the cells, and the text covers the rest, like a note you crossed out earlier.
- Naked single hints said the row, column and box had every other digit, even when one of those digits had only been crossed out. They now name that digit and give the real reason.
- A naked single's lines stop at its cell. They used to draw an X over the cell the digit goes in.

Please test:
- Play an Easy 3 or Medium game on hints. When one asks for a pair or a triple, can you see why those cells can't hold anything else?
- Watch for a hint that leaves a digit unexplained, and for lines that are hard to follow on a crowded board.

Internal:
- `BoardReading.explanation(ofCells:)` words what rules out each digit a set of cells can't hold. Naked singles use it, and so do naked and locked subsets still to be noted. Hidden subsets get their reasons in words too, as singles do.
- Two digits confined to the same cells are both named; only the first was.
- `GuidedSolveTests.claimsAreProven` plays games and checks these hints against the reader's reasons.
