New:
- Fixed hints that leaned on a hidden pair you hadn't found. A hint could name a pattern, like a 2-String Kite, that only works once two cells are down to a pair, while your notes still showed more digits in them.

Please test:
- In a Hard or harder game with all your notes filled in, take some hints and check that each one matches the notes on your board.

Internal:
- Snyder note reading locks two cells to a pair only when those two digits are both cells' only notes (HintEngine.snyderCandidates). New engine test from the reported position.
