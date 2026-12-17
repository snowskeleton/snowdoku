New:
- Guide Me, in the game menu (•••), walks you through the puzzle one move at a time, the way a Snyder solver plays it. It works on one digit at a time: that digit's singles, then its pairs, then the next digit. When pairs run out, it has you note every candidate one digit at a time, then moves on to techniques. You make every entry. The board shows the cell and why, the guide picks the digit, and a finger shows the tap or drag.
- The guide draws its reasons on the board. Each digit that rules cells out gets a ring and its own color, and a line runs from it along its row or column, crossing off each cell it rules out. Notes behind a reason (a box's pair, a lock) show in the same color.
- A move with several cells waits for you to finish it, even if you tap the cells one at a time. A tap near the edge of a cell the guide wants goes to that cell.
- A guided game doesn't count toward your statistics, streaks, skills or Game Center. Turn the guide off any time from the menu or the card.
- The guide's card sits over the pads. Tap the arrow to hide it and use the pads yourself, and tap Guide above the board to bring it back.

Please test:
- Turn on Guide Me in a new Easy game and follow it to the end. Each move should make sense, and the finger should show the right tap or drag.
- Turn it on partway through a Medium or Hard game. Try both pad layouts, with Smart Entry on and off.
- Make a move the guide didn't ask for. It should carry on from the new board.
- Check that the lines and crosses show where each crossed-off cell comes from, including over notes.
- When a move has several cells, tap them one at a time. The guide should stay on that move until it's done.
- Finish a guided game and check that your statistics didn't change.

Internal:
- New engine planner, GuidedSolve: reads notes the Snyder way, keeps a round of digits (most placed first), finishes notes in progress before reading the board, and picks drag paths that cross no other cell they'd change. Claiming counts as a box mark, so Easy 1 needs no full notes.
- Guided games carry wasGuided in the saved game. Their moves go into the solve report at hint level answer, and metrics events get guided=yes, plus guide_started and guide_stopped.
- GuideMove.rays (GuideRay: cause cells, the row or column, crossed cells, a lock's digits) come from the same reasons as the text. The board draws them in GuideRays, and NotesView colors the noted causes.
- A move's notes are held as pending until done, for removals and technique steps too. GuideMove.continues and GuidedSolve.trim keep the drawing and gestures steady while a move is part done.
- DEBUG: -puzzle <81> -guided [moves].
