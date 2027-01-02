New:
- Easier puzzles start with more numbers: 34 to 38 at Beginner, down to 22 to 24 at Master and 21 to 23 at Impossible. Every tier used to start with about 24.
- Daily puzzles change too, so until you update, yours may not match someone on a newer build.

Please test:
- Play a Beginner, an Easy and a Medium. Does each one start with about the right amount filled in?

Internal:
- `Difficulty.givens` holds the ranges. `Generator.fitGivens` adds givens without moving a puzzle's level or dropping its hardest technique, and `sudokugen bank-fit` does it to a whole bank.
- The bank keeps its order and its level counts. Puzzles already in range are unchanged; 999 with too many givens (mostly Master) were swapped for new ones of the same level.
