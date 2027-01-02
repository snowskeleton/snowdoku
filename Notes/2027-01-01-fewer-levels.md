New:
- Triples are now a Medium 3 technique. They're hard to spot without full notes, so Easy puzzles no longer need them.
- Beginner and Easy have one level each now, and Medium and Hard have three. A game you left unfinished moves to the level that replaced its old one (Easy 3 is now Medium 3). If two of them land on the same level, only the newer one is kept.
- In Lessons, Pair Singles moved to part 2 and Triples to part 3.
- Dailies up to Hard come from a new set of puzzles.

Please test:
- Play an Easy game. Is there any point where you can't find the next move without filling in every candidate?
- If you had a Beginner, Easy, Medium or Hard game in progress, check that it's still there and opens where you left it.

Internal:
- Levels merged: Beginner 1 and 2; Beginner 3, Easy 1 and 2; Medium 1 and 2; Hard 1 and 2. Kept levels keep an old raw value, retired ones still decode (`Level(stored:)`), commands take names (`Level(named:)`).
- Puzzle bank re-rated, refitted to each tier's givens and topped up; drills and campaign re-merged. Easy's `maxScore` is 650 without the triples.
- `Technique.isSingle` replaces checks for the Beginner tier, since Pair Singles are Easy now.
