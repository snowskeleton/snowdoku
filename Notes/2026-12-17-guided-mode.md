New:
- Guide Me, in the game menu (•••), walks you through the puzzle one move at a time, the way a Snyder solver plays it. It works on one digit at a time: that digit's singles, then its pairs, then the next digit. When pairs run out, it has you note every candidate one digit at a time, then moves on to techniques. You make every entry. The board shows the cell and why, the guide picks the digit, and a finger shows the tap or drag.
- The guide draws its reasons on the board. Each digit that rules cells out gets a ring and its own color, and a line runs from it along its row or column, crossing off each cell it rules out. Notes behind a reason (a box's pair, a lock) show in the same color. The guide doesn't tint the box or line it's working in, so you can practice spotting a box with one cell left.
- When the guide is done with a digit, it moves to a digit with a single in the box you just played in. If there isn't one, it checks the boxes you played in before that, and only then goes back to the most-placed order.
- Techniques that take notes out of other cells now draw their shape instead of highlights. This covers XY-, XYZ-, WXYZ- and W-Wings, X-Wings, Swordfish and Jellyfish (with or without fins), Skyscrapers, Kites, Turbot Fish, Pointing, Claiming, and naked and locked pairs and triples. The pattern is framed and joined in orange. Then teal arrows run from each cell that might hold the digit to the notes it rules out, and the arrows meet there. A wing's card text walks through it: "r1c7 is 4 or 9. If it's 4, r2c8 is 7…"
- Pairs are found box by box first. A row or column whose spots all fall in one box comes only after every box has been checked.
- A move with several cells waits for you to finish it, even if you tap the cells one at a time. A tap near the edge of a cell the guide wants goes to that cell.
- Undo and redo take the guide back and forth too: after an undo it shows the move it showed at that point.
- A guided game doesn't count toward your statistics, streaks, skills or Game Center. Turn the guide off any time from the menu or the card.
- The guide's card sits over the pads. Tap the arrow to hide it and use the pads yourself, and tap Guide above the board to bring it back.

Please test:
- Turn on Guide Me in a new Easy game and follow it to the end. Each move should make sense, and the finger should show the right tap or drag.
- Turn it on partway through a Medium or Hard game. Try both pad layouts, with Smart Entry on and off.
- Make a move the guide didn't ask for. It should carry on from the new board.
- Check that the lines and crosses show where each crossed-off cell comes from, including over notes.
- Check that each pair's reason reads as a box you could scan yourself.
- When a move has several cells, tap them one at a time. The guide should stay on that move until it's done.
- When the guide switches digits, check the new one starts near where you just played.
- Play to an X-Wing, an XY-Wing or a Kite (Hard or Expert) and check the drawing makes clear why each red note goes.
- Undo a few moves (⌘Z or the card's Undo) and check the guide goes back to its earlier moves, then redo.
- Finish a guided game and check that your statistics didn't change.

Internal:
- New engine planner, GuidedSolve: reads notes the Snyder way, keeps a round of digits (most placed first), finishes notes in progress before reading the board, and picks drag paths that cross no other cell they'd change. Claiming counts as a box mark, so Easy 1 needs no full notes.
- Guided games carry wasGuided in the saved game. Their moves go into the solve report at hint level answer, and metrics events get guided=yes, plus guide_started and guide_stopped.
- GuideMove.rays (GuideRay: cause cells, the row or column, crossed cells, a lock's digits) come from the same reasons as the text. The board draws them in GuideRays, and NotesView colors the noted causes.
- A move's notes are held as pending until done, for removals and technique steps too. GuideMove.continues and GuidedSolve.trim keep the drawing and gestures steady while a move is part done.
- GuidedSolve.marks checks every box alone (new marks, stale notes) before the row-or-column case.
- GuideMove.shape (GuideShape: core and end frames, joins, arrows with the notes they pass, note tones) is built from the step's highlights and houses. GuideShapeView draws it. Collinear arrows from one source merge into one.
- GuidedSolve.recentBoxes (boxes placed in, latest first, read from the board) picks the next digit in a round.
- Game.guideHistory keeps the guide's state per journal cursor; undo, redo and restart restore it.
- DEBUG: -puzzle <81> -guided [moves], and -guidedTo <technique> to follow the guide up to that technique.
