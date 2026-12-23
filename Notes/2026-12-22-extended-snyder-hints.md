New:
- When a move needs notes you haven't written, like the two spots of a hidden pair, the hint now names them.
- When pairs run out, the hint asks you to note the box with the fewest candidates left to add.

Please test:
- Write a cell's options in it (say 3 and 8, with nothing else noted in its box) and ask for a hint. It shouldn't say a note is missing elsewhere in the box anymore.

Internal:
- Snyder note reading: a digit noted in one cell of its box, beside other notes, is that cell's list, not the box's mark, unless it's what's left after the digit was crossed out of the box's other cells. A hidden pair written across two boxes keeps reading as a pair after one box is noted in full.
- Step.notesToWrite: the notes a Snyder player needs to see a hidden subset, Pointing or a Pair Single. The region and pattern hints ask for them.
