# Snyder first: plan

Status: built 2026-12-17 (branch `claude/snyder`). Written 2026-12-16 from a prototype run over the whole puzzle bank; the decisions are at the end. How hints read notes and ask for more was replaced on 2026-12-23: see [one-guide.md](one-guide.md). Level names here are from before levels were merged on 2027-01-01: Beginner 3, Easy 1 and Easy 2 are now Easy, and Easy 3 (triples) is part of Medium 3.

## Goal

Make the Snyder method the default way the app solves, hints and rates. A Snyder player notes a digit in a box only when it has two spots there (often three, if they sit on one row or column), places everything those marks allow, and switches to full notes only when they stop helping.

Full notes stay available. A setting switches hints to the full-notes approach, and Snyder players still get there on any puzzle above Easy 2, so the engine needs both.

## What the engine does today

- **Every hint assumes full notes.** `Board` holds every candidate of every cell, and each technique works from those.
- **The order isn't Snyder's.** `HumanSolver.allStrategies` starts `FullHouse, NakedSingle, HiddenSingle(box), HiddenSingle(line), Pointing`, so a naked single comes before a box hidden single.
- **Snyder's main move takes two steps.** "The 7s in box 4 are both in row 5, so r4c6 is the only 7 left in box 5" is a Pointing elimination (Easy 1) followed later by a hidden single. The hint names cells the player never noted, and the puzzle rates Easy.
- **Partial notes count as complete notes.** `HintEngine.hint` does `candidates & notes`. A Snyder cell holding only a corner 3 becomes a fake naked single, and a cell missing its answer triggers "Note every digit that fits first."

## Prototype results

The prototype lived in a scratch worktree, not on `dev`. It added a **Pair Single** strategy and a `snyder-study` command, then solved all 10,968 bank puzzles, about 520 per level. It made no wrong placements.

How a Pair Single works: it is a hidden single in a box or line, found once these marks are counted:

- **Box marks:** a digit with 2 spots in a box (or up to 3) that sit on one line blocks that line in the other boxes.
- **Locks:** two digits marked on the same two cells of a box take those cells away from every other digit.

### Pairs only, triples, chains

| Bank level | Singles plus pair singles (pairs only) | Pairs and aligned triples | Marks chained to a fixpoint |
|---|---|---|---|
| Easy 1 | 70% solved | 72% | 72% |
| Easy 2 | 42% | 43% | 43% |
| Easy 3 and up | 0% | 0% | 0% |

Aligned triples add little, and chaining marks adds nothing. **Use pairs and aligned triples, one level deep.**

### Level changes (technique level, before bumps)

With Pair Singles at Beginner 2 and Snyder solve order:

- Easy 1: 376 of 520 (72%) need nothing beyond singles and pair singles.
- Easy 2: 223 of 521 (43%) need nothing beyond them; 70 more drop to Easy 1.
- Easy 3 and every level above: no technique level changes.

### Solve shape

| Bank level | Pointing and Claiming steps per solve, today → Snyder order | Naked singles per solve, today → Snyder order |
|---|---|---|
| Easy 1 | 2.8 → 0.8 | 20.9 → 0.6 |
| Easy 2 | 3.6 → 1.8 | 22.6 → 0.8 |
| Medium 1 | 2.8 → 2.3 | 18.2 → 0.8 |
| Hard 1 | 3.7 → 3.3 | 19.3 → 1.1 |

Naked singles nearly disappear: box and line hidden singles (including pair singles) find those digits first. That matches how a Snyder player actually solves.

### Scores and bumps

Hidden singles and pair singles score more than naked singles, so totals rise about 50 points per solve. The median for the Beginner tier goes from 360 to 406. Keeping today's `Difficulty.maxScore` limits, 73 Beginner 2 puzzles would be bumped to Easy 1 and about 4% of Medium and Hard puzzles would move up a tier. These are side effects of the scoring, not real changes in difficulty, so the limits or the single scores need retuning (see below).

### When Snyder runs out

The Snyder toolkit is singles, pair singles, Pointing, Claiming and Hidden Pair. It solves 100% of Easy 1 puzzles, 86% of Easy 2 and none from Easy 3 up. Above that, the share of digits placed before the first move that needs full notes is:

| Tier | Median | Bottom quarter |
|---|---|---|
| Easy 3 | 24% | 16% |
| Medium | 38–53% | 28–39% |
| Hard | 34–41% | 25–29% |
| Expert | 28–33% | 20–24% |
| Master | 16–21% | 11–14% |
| Impossible | 2% | 0% |

So from Medium through Expert, a Snyder player places about a third of the digits before switching to full notes. The switch is part of nearly every game above Easy 2, and the hints have to handle it.

## Design

### The setting

Settings → Entry (or a new Solving page) gets **Solving method**: *Snyder* (default) or *Full notes*. It is stored in `@AppStorage` under the key `solvingMethod`. Help text goes under the setting.

The setting changes hints only:
- which solve order hints use
- how hints read the player's notes
- the hint that says it's time for full notes

It doesn't change ratings. A puzzle keeps one level, rated the Snyder way (see Rating).

### Engine

1. **New techniques: `pairSingleBox` and `pairSingleLine`.** They are the prototype's strategy, cleaned up:
   - marks are pairs and aligned triples, one level deep, plus two-digit locks
   - the highlights show the target cell, the mark cells that blocked it (`.secondary`), and any lock
   - the explanation names the marks, for example: "The 7s in box 4 are both in row 5. That leaves r4c6 as the only 7 in box 5."
   - category: singles
   - score: about 16 for box, 20 for line, retuned in step 5

   Each needs a name, summary and category, and goes in `Level.newTechniques`.

2. **A new level, `beginner3`, for pair singles.** This only adds to the Level enum, so stored raw values stay valid. It sits between Beginner 2 and Easy 1, which matches how the methods are taught: pairs in boxes come before eliminations.
   - On today's bank, about 600 puzzles become Beginner 3.
   - Easy 1 keeps about 214 puzzles and Easy 2 about 228, so both need topping up to 500.

   The alternative, putting pair singles in Easy 1 beside Pointing and Claiming, moves almost no puzzles, but then pair singles never get a level of their own.

3. **Two solve orders.** `HumanSolver` takes a method: `.snyder` or `.fullNotes`. Levels still gate both.
   - **Snyder:** Full House, Hidden Single (Box), Pair Single (Box), Hidden Single (Line), Pair Single (Line), Naked Single, then Pointing and everything after it as today.
   - **Full notes:** today's order, with the pair singles right after the plain singles. On a Beginner 3 puzzle a full-notes player has no Pointing yet, and a pair single is still the move.

4. **Rating uses the Snyder order.** It's the default method. It also reads difficulty better: a puzzle whose pointings only ever set up hidden singles is easier than one that needs an elimination noted on the board. `Rater`, `nextPlacementBottleneck` (skill attribution) and the generator all switch over. As a result, a pointing that leads straight to a placement is credited to Pair Single in the skill stats.

5. **Retune scores.** Re-run the `maxScore` calibration (`bank-tiers`, near the 98th percentile per tier) on Snyder solves. Today's limits would bump puzzles only because their singles are now counted as hidden singles.

### Hints

6. **Reading notes in Snyder mode.** A note the player never wrote proves nothing; a note the player took out does. That's the rule Smart Entry already follows. The hint board starts from the computed candidates and removes only what the player ruled out (`Journal.ruledOut`), instead of `candidates & notes`.
   - The removed-answer check (`missingCandidates`) stays.
   - The unfinished-notes check does not fire in Snyder mode.
   - The journal needs no new entry kinds.

7. **The switch to full notes.** In Snyder mode, when the next move is outside the Snyder toolkit, the hint says so before naming a technique: "Pairs won't get further here. Note every digit that fits in box 5." This reuses the `unfinishedNotes` flow, aimed at the box the next move lives in. Once that box is fully noted, hints carry on as in full-notes mode for those cells. A player who already noted everything never sees this hint.

8. **Pair Single hint levels:**

   | Level | Text |
   |---|---|
   | nudge | "You can place a digit." |
   | technique | "Try Pair Single." plus its summary |
   | region | the target box or line, and the box whose mark blocks it |
   | pattern | the marks (secondary) and the target cell |
   | answer | the explanation |

   When the player hasn't written the mark, the region and pattern levels say so: "The 7 has two spots in box 4."

9. **Full-notes mode:** hints behave as today, with the pair singles' place in the order from step 3.

### App, data and content

10. **Smart Entry needs no change.** Pointing counts once the player's notes of the digit in the box match its real spots exactly, which is a Snyder mark. So a press on the cell a pair single leaves enters the digit. Add an engine test that proves it.
11. **Fill:** in Snyder mode, consider a *Fill pairs* option that marks every digit with two spots in a box (open question).
12. **Puzzle bank:**
    - rebuild `Puzzles.tsv` with the new rating, adding generation for Beginner 3 and the Easy 1 and Easy 2 shortfall
    - `PuzzleBankTests.bundledRatingsStillMatch` will fail until then
    - this is overnight or cluster work
13. **Dailies:** `Daily.poolSize` pins the first N puzzles of each level so dailies stay stable. Re-rating moves puzzles between levels, so dailies change once on the release that ships this. Reset the pool sizes in the same change and say so in the build note.
14. **Drills:**
    - re-check `Drills.json` with `merge-drills`
    - mine drills for both pair singles
    - many Pointing drills will turn into pair single drills, since in Snyder order a pointing that ends in a hidden single is a pair single
    - mine more Pointing drills where the pointing doesn't lead straight to a placement
15. **Campaign and lessons:**
    - add a Pair Singles chapter after the singles chapters, with a hand-written lesson; the pictures are box marks and the line they block
    - `rivals(of:)` will now see a pair single in many Pointing and Claiming spotlights, so `campaign-merge` will drop those; re-mine that chapter
    - `CampaignChapter.singles` decides which chapters count as routine; decide whether pair singles join it after their own chapter
16. **Technique library and stats:** both techniques need pages. Skill stats pick them up through their category. The report server stores technique names as strings, so it needs no change.
17. **Tests:**
    - soundness tests for the new strategy
    - `SolverLevelTests` and `LevelTests` for Beginner 3
    - hint tests for Snyder note reading and the switch to full notes
    - the `HintPanelTests` UI class

## Order of work

1. Engine: the techniques, Beginner 3, the two orders, the rating switch and the score retune, with tests.
2. Overnight: rebuild the bank, top up Easy 1, Easy 2 and Beginner 3, re-merge and mine drills, re-mine the campaign chapters `rivals` drops.
3. Hints: Snyder note reading, the switch-to-full-notes hint, pair single text.
4. App: the setting, the lesson and chapter, the library pages, Fill pairs if wanted.
5. A build note for each step that lands.

Steps 1 and 2 have to land together, because the bank checks fail in between. The setting can stay behind a flag until step 4.

## Decisions (2026-12-17)

- **Pair singles are Beginner 3**, a new level between Beginner 2 and Easy 1, with their own campaign chapter (Pair Singles, part 1) and drills.
- **Fill stays as it is.** It fills every candidate in both methods; there is no "fill pairs".
- **The setting lives on Settings → Entry**, under Notes: Solving method, Snyder (default) or Full notes.
- **The name is Pair Single**, Box and Line variants.
- **How hints read Snyder notes** (replaced, see one-guide.md)**.** A digit noted in some cells of a box is read as that box's marks: the digit can only be in those cells. Two digits noted in the same two cells lock them. A note never written proves nothing. A hint whose move removes a candidate from cells the player hasn't noted writes the digit's remaining spots in that box as notes when applied, so the next hint can see the mark; this needs no new journal entries. Marks that leave out the answer cell get the missing-notes hint.
- **The switch to full notes** (replaced, see one-guide.md)**.** When the next move isn't in `SolvingMethod.snyderToolkit` and its pattern cells aren't fully noted, the hint says pairs won't get further and names the box with the most missing notes.
- **Rebuilt data:** the bank was re-rated (Easy 1 and 2 topped up, Beginner 3 generated), so dailies changed. Drills for pointing, claiming and the pairs were topped up, and their tutorials re-cut with `campaign-cuts`, because a pair single now often opens those old spotlights.
