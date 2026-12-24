New:
- Note style now works with Smart Entry as soon as you change it. Manual moves the notes already on the board to the grid, and Auto puts pairs and triples back in the middle.

Please test:
- With Smart Entry on, note a pair, then set Note style to Manual in the middle of the game. The pair should move to the grid, and so should anything you note next. Then go back to Auto.

Internal:
- Auto notes are drawn by the setting as it is now (`Game.drawsCentered`), on every pad. Smart Entry writes only Auto notes, so a digit already armed follows the setting too.
- The Note style footer mentions the Center key only with the mode switch, the one pad that has it.
