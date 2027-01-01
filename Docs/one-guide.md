# One guide for hints and Guide Me

Status: built 2026-12-23 (branch `claude/one-guide`); differences from the plan are at the end. Written the same day, from an audit of the hint and guide code that ran simulated players over the puzzle bank.

## Goal

Hints and Guide Me walk a player through a puzzle one step at a time: notes added as they're needed, digits entered, then advanced moves, until it's solved. It should feel as human as possible, and the code should be simple enough to hold in your head:

1. **Read** the board: what each cell can still hold, and why not.
2. **Plan** the next move: one thing the player can do on the board they see.
3. **Show** it. The guide shows it whole; a hint reveals it in stages.

## What's wrong today

- Hints name techniques whose notes aren't on a Snyder board ("remove 8 from r1c3" with no 8 there), so the same hint comes back with nothing to do. A player who writes every pair and does what hints say finishes 46% of 1,800 games; with Apply, 89%. The guide always finishes.
- `HintEngine.snyderCandidates` treats a digit noted anywhere in a box as the full list of its spots there. `markNotes`, `notedSubsets` and `snyderMissing` pile exceptions on that guess. Patching it again only moves the failures.
- When pairs run out, the guide asks for every candidate on the board (97 notes in a row on one Medium 2 puzzle), even when only a naked single is needed.
- Six pieces of code answer "what can go here?" with different rules.

## Rules of the design

- **A written pattern counts only if the board agrees:** every spot the digit still has in that house is noted (a naked subset: each cell's notes hold everything the cell still can). An incomplete one proves nothing and is never reported as a mistake.
- **A note the player crossed out counts** (`Journal.ruledOut`). A note never written proves nothing.
- **The reader never sees the solution.** Only the planner's fixes do: a wrong digit, or a crossed-out note that was the answer.
- **Every move changes the board the player sees.** Never "remove" a note that isn't there.
- **The reason shown is the reason used.** The reader records why it rules a spot out; text and rays come from that, not from a second search.
- **A move proves what it says.** One that says what a cell can hold, or where a digit fits, gives a reason for every digit or spot it rules out: a line from what does, and words when that's a pattern or a note crossed out. A pattern is drawn whole, in one color: every note that makes it, and none that isn't on the board. Its one digit alone looks like another pattern.

## The pieces

### `BoardReading` (engine)
Values, notes and `ruledOut` in; candidates and one reason per excluded digit out. Rules to a fixpoint: placed digits, crossed-out notes, pointing and claiming, hidden and naked subsets (2 to 4). Replaces `snyderCandidates`, `markNotes`, `notedSubsets`, `snyderMissing`, `GuidedSolve.candidates` and the search inside `Reasons`. `GuideDrawing` uses it.

Smart Entry's `boardCandidates` should share it, keeping its `Logic` options and its behavior. Its rules differ in places (its hidden pair needs the digits noted nowhere else in the house; it has no triples or quads). Where sharing would change what Smart Entry enters, keep Smart Entry's behavior behind options. If that ends up more complicated than two readers, leave Smart Entry alone and say so.

Pair Single stays as a technique, because ratings, drills and lessons use it. The planner doesn't ask the solver for it: its marks and locks are separate moves here.

### The planner (`GuidedSolve`)
In order:
1. Fixes: a wrong digit, clashing notes, a crossed-out answer.
2. One digit at a time, as today (most placed first; prefer where the player just played): cross out notes the reading rules out, place a single, note a pair (or three on a line).
3. The solver's next step on the reading's candidates, at the puzzle's level and within the campaign's allowed techniques, turned into a move:
   - a placement (naked singles come here, before any extra notes);
   - Pointing, Claiming or a subset: write its notes. The reading then does the rest, and stale notes are crossed out as step 2;
   - anything else: first note what it needs, then cross out. A single-digit technique needs every spot of that digit on the board. The others need full lists in the pattern's cells and the targets.
4. The solver's brute-force answer only when nothing applies.

There is no whole-board notes stage. The only state is the move in progress (so half a move is finished first) and where the player last played. If the player walks away from a note move without starting it, don't insist on it: read the board again. Keep undo and redo showing the move shown at that point.

### Hints
In an ordinary game a hint is the planner's next move, revealed in five levels: nudge, technique (or kind of move), region, cells, answer. Apply does exactly the move shown. Reopening on an unchanged board shows the same hint at the same level; a half-done move comes back as what's left. Wrong digits keep their "Go back" behavior.

Drills, tutorials, spotlights and games that start with notes on the board keep `HintEngine`'s full-notes path, which works. The hidden "Solving method: Full notes" setting keeps it too.

Losing "there are N of these" and "nearest the selected cell" for ordinary games is accepted. Prefer the selected cell's box for a single if it's cheap.

### Deleted once nothing uses them
`notesToWrite`, `notesShowSpots`, `snyderMarks`, `UnfinishedNotes(needing:)` and its after-pairs text, `HintEngine`'s Snyder branch, `snyderToolkit`, `pending` and `staleInHouse` as separate ideas, the whole-board notes stage. `Step.unfinished` stays only if the full-notes path still needs it.

## Traps

- Crossing out a just-written note is journaled as `.takenBack` (BoardRules, for Smart Entry), so it isn't in `ruledOut`. A cross-out the guide or a hint asked for must count as an elimination, or the planner loops. The player's own take-backs keep today's rule.
- With Smart Entry on, some digits the planner proves can't be proven by Smart Entry; `guidedHold` handles that.
- Technique text such as "remove 8 from…" is wrong for a move that writes notes. Word each move by what it asks for.
- Removing one half of a pattern (a Unique Rectangle) can break it: finish the move in progress first.

## Order of work

One branch, one commit per step, each passing its tests.

1. Whole-game tests that follow hints literally and with Apply. Show they fail on today's code before fixing anything (Easy 2 `386......5.7....64.9....8.5.....87..8...9..3....24.....3.......2785.....61.3....2` loops on Apply at hint 13).
2. `BoardReading`, with tests, used by the guide and `GuideDrawing`.
3. The planner: naked singles, patterns as notes to write, notes only as needed.
4. Hints from the planner: engine text by level, `Game`, `HintPanel`, `BoardContext`, metrics, the move log.
5. Smart Entry on the shared reader, if it stays simple.
6. Delete what's dead, update `CLAUDE.md`, `Docs/snyder.md` and the build note.

Small fixes along the way: "Look for a easy move"; cross-outs titled "Pair"; the circular reason "The 4 in box 8 is in one of its noted cells".

## Done when

Tests kept in the repo (a few puzzles per level, quick) and a larger one-off run (200 per level, Beginner 1 to Master 3) both show:

- following every move, and pressing Apply on every hint, finishes every game, and every move changes the board;
- the player who writes every pair and asks when stuck finishes every game;
- so does one who does half of each move, and one who strays (own digits, cell lists, row pairs, half-written pairs, erased notes, wrong digits, Fill);
- no placement or cross-out disagrees with the solution, and no hint calls a note missing unless the player crossed it out;
- the longest run of notes averages about what the prototype got (18 on Easy, 22 on Hard, 28 on Master);
- Beginner and Easy puzzles never need every candidate on the board.

Existing engine and logic tests pass. Tests that asserted the old behavior are updated or deleted, not worked around.

## What was built differently

- **The reader stops early.** `BoardReading` doesn't run on past the first pattern that rules out a noted digit: those notes are `stale`, and get crossed out before anything is built on them. That keeps each reason about notes the player still sees, and needs no list of pending removals.
- **It knows only what's been taught.** In early campaign chapters the planner uses the chapter's techniques: no pairs before Pair Singles, no triples or quads until the solver has them (`largest`). The chapters that teach pairs do name the pair itself: the pairs a Pair Single is made of are cross-outs of their own, titled "Hidden Pair" or "Pointing".
- **Triples and quads wait.** If a digit can go in without crossing out what a triple or quad rules out, it goes first.
- **Smart Entry keeps its own reader.** Sharing would need `BoardReading` to have a mode that doesn't stop, one that stops at pairs, a stricter hidden pair (its digits noted nowhere else in the house) and a switch per pattern, which is more to understand than two short readers.
- **`Step.unfinished` stays** for the full-notes path. Ordinary games finish a half-done move with `GuideMove.rest`.
- **A missing note starts at the nudge**, like any other hint, instead of giving the note away at once.
- **Three on a pair** (added 2026-12-28): a digit with three spots in a box is also noted when two of them hold another digit's noted pair, since that's how a hidden triple starts. Over 100 puzzles a level it comes up 1 to 7 times a game. From Easy 3 to Expert 4 the guide then asks for 25 to 50% fewer notes for techniques, and total notes change by -1 to +9%.
- **Hidden before naked, and no detours** (added 2027-01-01): the planner used the full-notes order, so it asked for a naked triple, which takes a search of what cells hold, where a hidden one was a note away. Now it tries hidden subsets first (`HumanSolver.guideStrategies`), and skips any step the next digit doesn't need (`nextNeededStep`). It looks at most 12 steps ahead, which keeps the worst Master 3 hint near 0.1 s on a Mac. A hidden subset's region hint asks the scanning question instead of only naming the house (`GuideMove.scan`).
