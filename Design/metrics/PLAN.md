# Solve analytics: plan

Status: plan only, nothing built. Written 2026-11-29 while the user was away; open questions are at the end.

## Goal

Every solve sends its data to our own server, which stores and aggregates it. It has to stay private: no personal information, only game data, and no player can be followed for longer than about 10 days before their ID resets. We want stats on everything. Above all we want to compare solves of the *same puzzle* across players, to learn which techniques people really use, how fast, and in what order, and to compare that with what our solver does.

## What already exists

A first pass is already in the app, unused:

- `App/Statistics/SolveReport.swift`: a per-game summary (schema 1). It has the givens as played, kind, tier, hardest technique, time, mistakes, hints, and the `TechniqueMove` list.
- `App/Statistics/ReportQueue.swift`: a JSON file of pending reports in Application Support, capped at 500, with `remove(ids)` for acknowledged uploads. Nothing uploads yet.
- `StatsStore.recordMoves` queues a report when a game is finished or a drill is found.
- `TechniqueMove` (`App/Game/Model/TechniqueMove.swift`): one record per correct placement, with the technique that cell needed (`HumanSolver.placementTechnique`), time on the move, mistakes, the furthest hint level, and whether a hint's Apply made it.

It falls short of the goal in four ways:

1. **The install ID is permanent** (`UserDefaults "installID"`). It has to rotate.
2. **Only placements are recorded.** Notes, erases, undo/redo, pauses, selection and input method are lost, so we can't see *how* a player found a move, or whether they eliminated candidates the way the solver does.
3. **Puzzle identity is weak.** The report carries the transformed givens, so two players who got different random transforms of the same bank puzzle look like two puzzles. Free Play doesn't remember which bank puzzle or transform it served (`PuzzleBank.random` drops both); only campaign games keep `CampaignContext.puzzleID`.
4. **Unfinished games are never reported.** A game given up on says as much about difficulty as one finished.

The plan keeps the queue and the idea of `SolveReport` and replaces the rest with schema 2.

## 1. What to collect

### 1.1 Per-move event log

A new `GameLog` (in `App/Game/Model/`) records every action in order. It's saved in `GameRecord`, so a resumed game keeps its log. Each event has a game-clock time in milliseconds (paused time excluded, from `Game.elapsed()`), a type, and a few small fields. Cells are 0–80 and digits 1–9, in the coordinates the player saw; they're mapped to canonical coordinates when the report is built (section 2).

| Event | Fields | Comes from |
|---|---|---|
| `place` | cell, digit, correct?, source, replaced digit | `Game.place` / `writeValue` |
| `clear` | cell, old digit (value erased, or re-entered digit with `reenterUndoes`) | `writeValue`, `erase` |
| `note+` / `note-` | cell, digit, kind (grid/center/auto), source | `toggleNote`, `apply(_:to:)` for strokes and multi-select, `removeArmedNote` |
| `autoNote-` | cells, digit | peer notes cleared by a placement when `autoRemoveNotes` is on (logged as one event per placement, kept apart from deliberate removals) |
| `eraseNotes` | cells | `erase` on note-only cells |
| `fill` | how many notes added | `fillNotes` |
| `undo` / `redo` | how many steps; resulting board diff size | `undo`, `redo` |
| `hint` | level reached (0 nudge … 4 answer), hint kind (`step` + technique, `unfinishedNotes`, `missingCandidates`, `wrongValues`, `solved`) | `requestHint` (first press and each Show more) |
| `hintApply` | hint kind, technique | `applyHint` |
| `refused` | cell, digit | typo protection (`refuse`, `mayMove`) |
| `revealed` | cell | a delayed mistake shown (`unrevealed` → `revealed`) |
| `bounce` | cell, digit, feedback kind | spotlight drills (`bounce`) |
| `select` | cell, or cell set size for multi-select; source (tap, arrow, option-arrow, cmd-arrow, drag) | `selected` didSet, `moveSelection`, `beginStroke` |
| `arm` / `disarm` | digit, small?, kind | `tapDigit` with no selection, Esc |
| `padMode` | new mode | `padMode` didSet, `switchEntryMode` |
| `pause` / `resume` | reason: background, left board, sheet | `pauseClock` / `resumeClock`, `RootView` scenePhase |
| `autoComplete` | cells left | `autoComplete` |
| `finish` / `abandon` | | `checkComplete`; abandon when the slot is replaced or the game goes stale (below) |

`source` is one of: pad tap, keyboard, drag stroke, multi-select, shift-click, right-click, hint apply, auto-complete. That's what lets us compare input styles.

**Encoding.** In memory and on disk, each event is a compact array, `[ms, type, a, b, c]`, with small integer codes for type and source, not a keyed object. JSON costs about 15–25 bytes an event. A Hard game runs to roughly 60 placements, 200–400 note changes, and a few hundred selections, so 600–1000 events: about 15–20 KB raw, 4–6 KB gzipped. An Impossible game with heavy note work might reach 3000 events, about 60 KB raw. That's small enough that we never need to sample.

Selections are the noisiest events. Arrow-key runs are merged into one event (from, to, count) when they come within 300 ms of each other. If size ever matters, selections are the first thing to drop.

### 1.2 Per-solve summary

Computed from the log when the report is built, so the server can query it without replaying anything. It's a superset of today's `SolveReport`:

- **Identity:** report UUID (the game ID, so re-sends are idempotent), canonical puzzle (section 2), bank reference if any, rotating install ID (section 3).
- **Outcome:** finished / abandoned / auto-completed, cells left at abandon or auto-complete.
- **Time:** active seconds, number of pauses, time in background (as a count of pauses, not wall times), seconds to first placement, seconds per placement.
- **Effort:** placements, wrong placements (revealed and refused separately), note adds and removes (deliberate and auto separately), Fill used and when, undo and redo counts, entry mode switches, selections.
- **Help:** hints by kind and by furthest level, hint applies, the techniques hints named.
- **Rating, as served:** tier, level, technique level, total score, hardest technique, technique counts (all in `Rating`; the bank line has them), and the engine version that rated it.
- **Moves:** today's `TechniqueMove` list (placement technique, time, mistakes, hint level, applied), plus elimination attribution (1.4).
- **Mode-specific:** daily key; campaign chapter, step and allowed techniques (`CampaignContext`); drill technique, clean or not (`campaignDrillClean`), attempts and refusals; spotlight level for lessons; practice technique; first-digit run (`FirstDigitRun`).

### 1.3 Context

Sent with each report. Each item is coarse on purpose:

- **Mode:** free play (level or "All tier"), daily, campaign, drill (library or campaign), lesson, practice, imported (later).
- **Settings in force:** `padLayout`, `noteNotation`, `mistakeMode`, `delayMistakes`, `protectValues`, `reenterUndoes`, `autoRemoveNotes`, `autoComplete` and threshold, `highlightPeers`, `highlightSame`, `showTimer`, `shiftClickNotes`, `rightClickRemovesNote`. These are taken when the game ends; a change mid-game is logged as an event (cheap, and rare).
- **Platform:** iOS / iPadOS / macOS, OS major version, device class (phone, pad, mac), pointer or keyboard used during the game (yes/no), app version and build, engine/data version (bank, drills, campaign file hashes, truncated).
- **Accessibility:** Dynamic Type bucket (default / larger / accessibility sizes). Helps judge layout, and it's coarse enough not to identify anyone.
- **Never sent:** device model, device name, locale or region, time zone, IDFA/IDFV, Game Center ID, IP-derived location, and wall-clock time beyond the UTC day.

### 1.4 Mapping player moves to techniques

The question we most want answered is "which technique did the player use here?" There are two kinds of moves.

**Placements.** These are already done on device: `closeSegment` replays the position before the move through `HumanSolver.placementTechnique`. That stays.

**Eliminations** (note removals) are new. For each deliberate `note-` event, rebuild the player's board and notes at that moment from the log, and ask the solver which techniques remove that candidate from *that* notes state. `HumanSolver.allMoves(board, upTo:, includeChains:)` already returns a `MoveSet` with every elimination and the techniques that justify it. Each removal gets one of these labels:

- **justified** by a technique, the easiest one listed;
- **unjustified-correct**: the candidate isn't in the solution, but nothing up to the puzzle's level removes it yet (a guess, a pattern we lack, or the player working ahead on notes they hadn't finished);
- **wrong**: the candidate is the solution digit, which is a mistake the app doesn't count today.

Several removals in a row with the same justifying step are grouped into one *player step*. That lets us say "the player did an X-Wing here, 14 s after their last move" and compare it with the step the solver would take from the same position.

**Where it runs.** Both places, for different reasons:

1. **On device, at report time**, in the background after the game ends. The device has the engine, the work fits the existing `Task.detached` pattern, and the server stays dumb (a Worker can't run Swift). It costs at most a few seconds of background CPU for a long game; `allMoves` is called once per distinct notes state, not once per event. The result goes in the report as `attribution`, tagged with the engine version.
2. **Offline, from the raw logs.** The server keeps every raw report, so when the engine improves (new techniques, the HoDoKu-gap fixes in `TODO.md`) we re-run attribution over all history with a new `sudokugen analyze-reports` command, on the Mac or the cluster, reading the R2 dump. On-device attribution is a convenience; the raw log is the source of truth.

**Solver path comparison.** For each report, the server (or offline tool) also has the solver's own path for the canonical puzzle, stored once per puzzle. Per-player comparisons fall out from that: the order techniques were used, steps the player skipped (a placement made where the solver needed a harder technique first, meaning they found an easier route, guessed, or used something we lack), and techniques used earlier or later than the solver would.

## 2. Puzzle identity

**Recommendation: canonical minlex form, computed on device. The report's puzzle, log and attribution are all expressed in canonical coordinates. The bank reference is sent alongside as a hint.**

How it works:

- `GridTransform` covers digit relabeling, band and row-in-band shuffles, stack and column-in-stack shuffles, and transpose. That's the full set of validity-preserving sudoku symmetries (about 1.2 × 10¹² of them), and ratings are invariant under it.
- The **minlex form** of a puzzle is the lexicographically smallest 81-character string (empty = 0) over all of those transforms. It's the standard canonical form in the sudoku community, so imported puzzles from elsewhere can be matched against outside databases too.
- New engine API: `Canonical.form(of: Grid) -> (grid: Grid, transform: GridTransform)`, where `transform.apply(puzzle) == grid`. Search the 2 × 1296 row arrangements, choose columns and digit labels greedily with pruning, and keep the best. Known implementations run in well under a millisecond per puzzle. It needs a test that every `GridTransform` of a puzzle maps to the same form, plus a few published minlex values.
- At report time, the device computes the canonical form and transform, then maps every cell and digit in the log, moves and attribution through the transform. The server receives everything in canonical coordinates, so two players' solves line up cell for cell with no server-side geometry.
- The puzzle's ID on the server is the canonical string itself (81 chars), with a short hash used as a key where convenient (first 16 hex of SHA-256).
- `bankRef`, when the puzzle came from the bank: the tier and the index of the line within its tier. Free Play needs to keep this, so `PuzzleBank.random` returns the `BankedPuzzle` and transform with the `GeneratedPuzzle`, and `Game`/`GameRecord` gain an optional `origin` (bank tier+index, campaign pool, drill index, daily seed, generated, imported). It's a convenience for joins and debugging; identity always comes from the canonical form.
- A new `sudokugen canon` subcommand writes the canonical form of every bank line, drill and campaign puzzle. The server loads that once as a `puzzles` table carrying our rating, so reports join to ratings even across engine versions.

Why not send givens plus the transform: it works, but every analysis would have to undo transforms server-side (JavaScript reimplementing our geometry), and generated, practice or imported puzzles have no bank origin to transform back to. Canonical form handles all of them the same way.

Caveats:

- Puzzles with automorphisms (symmetric puzzles) have several transforms that reach the same minlex string. The device picks the first one found, deterministically. Two players' cells can then differ by a symmetry of the puzzle. Technique, timing and order analyses aren't affected; per-cell heatmaps of symmetric puzzles are slightly blurred. That's acceptable.
- Drills start mid-solve. Their identity is the canonical form of the *starting position* (givens plus filled cells), sent with the original givens' canonical form under the same transform.

## 3. Privacy

### 3.1 Rotating install ID

- `AnalyticsID` replaces `ReportQueue.installID`: 128 random bits and the date they were made, in UserDefaults (not the Keychain, so a reinstall resets it as well).
- **It rotates once it's 10 days old**, checked when a report is built. The new ID is fresh random bits and is never derived from the old one, so nothing links them. The old `installID` key is deleted on first launch of the new version.
- A report carries the ID that was current when its game ended, even if it's uploaded after a rotation, so a solve is never attributed to the next window's ID.
- Reports older than 30 days that were never sent are dropped from the queue.
- A game that spans a rotation goes under the new ID. Its log only has game-relative times, so nothing ties the two windows together.

Ten days of one ID lets us weigh a solve by the same player's other recent solves (skill-adjusted difficulty), measure within-window learning (does a player's X-Wing time drop after a drill?), and catch duplicates, while long-term tracking stays impossible.

### 3.2 What the server keeps

- **No IP addresses.** The Worker reads the body and never logs `CF-Connecting-IP`. Workers Logs and Logpush stay off, or are set to drop request headers, and the Worker has no `console.log` of requests. Rate limiting uses Cloudflare's rate-limiting binding, which keeps counters in memory only.
- **No device identifiers**, no IDFV, no Game Center ID, no ATT prompt (we don't track, so none is needed).
- **Coarse time:** the UTC day of the finish (the existing `DailySchedule.key`), never a timestamp. In-game times are relative to the game's start.
- **ID expiry server-side as well:** after 60 days, a nightly job replaces the install ID in raw rows with null. The ID is only useful while it's current. Aggregates never contain it.
- **Raw logs are kept indefinitely** for re-analysis. They contain only game data under expired random IDs.

### 3.3 Controls

- Settings → Privacy → **Share solve data** toggle, on by default (opt-out, as the user asked). Turning it off stops building reports, empties the queue, and deletes the ID. Turning it back on starts a fresh ID.
- A one-line explanation under the toggle, and a link to the privacy policy.
- A one-time card on first launch after the update (or in What's New) saying what's collected and where to turn it off. It shows once and doesn't block play.
- **Build-time switch:** DEBUG builds and UI tests never upload (they'd pollute data). The server's `/v1/config` can also turn uploads off or sample them remotely.

### 3.4 App Store privacy label

Declare, all marked **Data Not Linked to You** and **not used for tracking**, purpose **Analytics** (and **App Functionality** later if the app shows crowd stats):

- **Usage Data → Product Interaction** (taps, moves, settings in force).
- **User Content → Gameplay Content** (the puzzle and how it was played).

Nothing else applies: no contact info, identifiers, location, diagnostics or purchases. The rotating random ID isn't an "Identifier" in Apple's sense (User ID / Device ID), because it's tied to no account or device. Even so, declaring it as "not linked" is the honest reading.

### 3.5 Privacy policy text (draft)

> Snowdoku can send anonymous solve data to our server: the puzzle, the moves you made and when (counted from the start of the game), hints, mistakes, which game mode and settings you used, your app version and whether you're on iPhone, iPad or Mac. It's tagged with a random code that changes every 10 days, so solves can't be followed over time and aren't connected to you, your device or your Apple Account. We don't collect your name, contacts, location, or device identifiers, and our server doesn't store IP addresses. We use the data to improve puzzle ratings, hints and lessons, and may publish aggregate statistics. You can turn this off at any time in Settings → Privacy; doing so deletes anything not yet sent.

## 4. Transport

- **When:** after each finished or abandoned game, at launch, and when the app goes to the background (with a short `beginBackgroundTask` on iOS). Nothing is sent while a game is on screen.
- **Abandoned games:** reported when Free Play replaces a tier's slot, when a campaign or drill game is left for another, or when a saved game hasn't been touched for 10 days (checked at launch). That also keeps abandoned reports inside one ID window.
- **Batching:** one `POST /v1/reports`, up to 50 reports or 256 KB before compression, whichever comes first. The body is gzip-compressed JSON (`Content-Encoding: gzip`). Typical batch: 1–5 reports, a few KB.
- **Offline queue:** the existing `ReportQueue` file, now capped at 500 reports, 5 MB, and 30 days. Oldest are dropped first.
- **Retries:** exponential backoff (1 min doubling to 6 h, with jitter), reset on success. A 4xx other than 429 drops the batch, since resending won't help; it's logged in DEBUG only.
- **Idempotent:** the server returns the IDs it stored (or already had), and the app calls `remove(ids)`. Re-sends are harmless.
- **Schema versioning:** each report carries `schema` (2 for this plan) and `engine` (an engine/data version). The server accepts any schema it knows, stores unknown future ones raw in R2 without parsing, and `/v1/config` can name a `minSchema` below which the app stops sending (if an old version is producing bad data).
- **Authentication:** none beyond HTTPS. An app key in the binary would be trivial to extract, so instead the server validates content: the canonical puzzle must be valid with a unique solution, placements must match the solution's correctness flags, and times must be monotonic. Implausible reports (a Master puzzle solved in 20 s with no notes) are flagged, not dropped. Rate limits apply per edge, not per IP.

Payload sketch (schema 2):

```json
{
  "schema": 2, "id": "<game uuid>", "aid": "<rotating id>", "day": "2026-11-29",
  "app": "0.3 (8)", "engine": "e5f1c2", "platform": "iOS", "os": 27, "device": "phone",
  "mode": "free", "outcome": "finished",
  "puzzle": "000000010400000000020000000000050407008000300001090000300400200050100000000806000",
  "start": null, "bankRef": {"tier": "hard", "index": 412},
  "rating": {"level": "hard3", "techniqueLevel": "hard3", "total": 2140, "hardest": "xWing"},
  "settings": {"padLayout": "twoPads", "noteNotation": "manual", "mistakeMode": "conflicts", "...": "..."},
  "summary": {"seconds": 731.4, "pauses": 2, "placements": 58, "wrong": 1, "notesAdded": 212, "...": "..."},
  "moves": [["hiddenSingleBox", 12.1, 3.4, 0, null, false], "..."],
  "attribution": [[1834, "xWing", 3, "justified"], "..."],
  "log": [[0, 1, 40, 0, 0], [1834, 3, 12, 5, 1], "..."]
}
```

## 5. Server sketch

Assume a Cloudflare Worker, though nothing here depends on it.

**Endpoints**

- `POST /v1/reports`: validates, writes the raw batch to R2, and inserts summary rows into D1. Returns `{stored: [ids]}`.
- `GET /v1/config`: `{enabled, sample, minSchema}`, cached for a day by the app.
- Later, optionally: `GET /v1/puzzle/<hash>` for aggregate stats on one puzzle (median time, percent solved, typical techniques), for an in-app "how others did" after a daily. Aggregates only.

**Storage**

- **R2, raw:** `raw/<day>/<batch uuid>.json.gz`, exactly as received. This is the source of truth, re-processable forever. A Hard game is about 5 KB gzipped; at 1000 games a day that's about 150 MB a month.
- **D1, queryable:**
  - `puzzles` (canonical hash, givens, our rating, solver path as JSON, source: bank, campaign, drill, generated, imported), seeded from `sudokugen canon`;
  - `solves` (one row per report: the summary fields, outcome, mode, settings as columns, aid, day, schema, engine);
  - `moves` (one row per placement or attributed player step: solve id, index, technique, seconds, hint level, mistakes, justified/unjustified/wrong);
  - rollups (below).
  D1's 10 GB limit holds years of summary and move rows at that volume; raw logs stay in R2.
- **Analytics Engine** isn't needed. It samples and suits counters more than per-puzzle joins. Maybe later for a live dashboard of report volume.

**Jobs**

- **Nightly cron** (Worker scheduled trigger): rebuild rollups for the last few days:
  - `puzzle_daily(puzzle, day, solves, finished, median_seconds, p25, p75, hint_rate, mistake_rate)`
  - `technique_daily(technique, level, day, uses, median_seconds, unaided_rate, hint_rate, applied_rate)`
  - `level_daily(level, mode, day, starts, finishes, abandons, median_seconds, hints_per_game)`
  - `settings_daily(setting, value, day, games)`.
  Also null out install IDs older than 60 days.
- **Offline (Mac or cluster):** `sudokugen analyze-reports` pulls R2 (via `rclone` or the S3 API), re-runs attribution with the current engine, compares with solver paths, and writes Parquet or CSV for DuckDB notebooks. Heavy questions go here, not in the Worker.

**Example analyses**

1. **Technique usage vs solver path.** For each player step, compare its technique with the solver's step from the same position. That tells us which techniques players find *in place of* the one we rank first (e.g. players clear with a Hidden Pair what the solver does with Pointing), how often people reach a position the solver can only pass with a harder technique (they guessed, or used something we lack), and which steps they consistently skip.
2. **Speed per technique.** Median seconds per move by technique and level, unaided moves only, adjusted per player within the 10-day window: a player's time on X relative to their own time on singles, so fast players don't skew it. This drives the next item.
3. **Rating calibration.** Regress solve time, abandon rate and hint rate on our `Rating` (level, total score, technique counts). Puzzles far off the fit are mis-rated; techniques whose real cost is far from `Technique.score` are mis-scored. Feed corrected scores back into `Technique.score` and the `Difficulty.maxScore` bump thresholds, then re-rate the bank (the CLAUDE.md recipe). This is what `SolveReport` was first built for.
4. **Hint usage per level.** Hints per game and the furthest level reached, per technique and level. A technique where most hints go to "pattern" or "answer" needs a better guide or more campaign time. Hints of kind `unfinishedNotes` show how often notes, not technique, are the blocker.
5. **Campaign funnel.** Per chapter and step: starts, finishes, retries (hinted solves don't count), boss skips, drill-round pass rate. Finds the chapter where people stop.
6. **Drill effectiveness.** Within one ID window: a technique's unaided rate in Free Play before and after the player drilled it.
7. **Input and settings.** One pad vs two, Manual vs Auto notes, `delayMistakes` on vs off: effect on time and mistakes per tier. Settings defaults could follow from it.
8. **Note strategy.** Fill-notes users vs hand-noters: time, mistakes, and how many unjustified eliminations each makes.
9. **Daily difficulty.** Spread of dailies' median times per tier, to keep the daily pool even (`Daily.poolSize`).
10. **Imported puzzles** (later): which outside puzzles people bring, and how our rating does on them.

## 6. Phased implementation

Each phase ships on its own and is useful alone. Phases 0–2 send nothing.

**Phase 0: engine, puzzle identity**
- `Engine/Sources/SudokuCore/Canonical.swift` (new): minlex form and transform; `GridTransform.inverse` and `compose`; cell and digit mapping helpers.
- `Engine/Sources/SudokuCore/Generator.swift`: the `GridTransform` helpers above.
- `Engine/Tests/.../CanonicalTests.swift` (new): every transform of a puzzle gives the same form, known minlex values, and speed (all bank puzzles in a few seconds).
- `Engine/Sources/sudokugen/`: a `canon` subcommand.

**Phase 1: app, the event log (local only)**
- `App/Game/Model/GameLog.swift` (new): event enum, compact Codable, append API, arrow-run merging.
- `App/Game/Model/Game.swift`: log calls in place, writeValue, toggleNote, apply/strokes, erase, fillNotes, undo/redo, requestHint/applyHint, refuse/reveal, bounce, selection/arm/padMode, pause/resume, autoComplete, checkComplete. Logging only; behavior must not change.
- `App/Game/Model/GameRecord.swift`: `log` and `origin` (optional, so old saves load).
- `App/Root/PuzzleBank.swift`, `App/Root/GameStore.swift`: keep the bank origin and transform; report abandoned games when a slot is replaced.
- `App/Root/RootView.swift`: pause and resume reasons.
- Tests: unit tests that a scripted game produces the expected log, and a UI test that a short game's saved record has a log that replays to the final board.

**Phase 2: report v2, rotating ID, Settings (still local)**
- `App/Statistics/SolveReport.swift`: schema 2 (summary, context, canonicalized log and moves, attribution placeholder).
- `App/Statistics/AnalyticsID.swift` (new): rotating ID; migrate away from `installID`.
- `App/Statistics/ReportQueue.swift`: byte and age caps, the ID per report, clear on opt-out.
- `App/Statistics/StatsStore.swift`: build reports for every mode (drills, lessons and campaign too), including abandons.
- `App/Settings/SettingsView.swift`, `App/Settings/Prefs.swift`: Share solve data toggle, privacy link; the one-time notice.
- `App/Statistics/ReportCanonicalizer.swift` (new): mapping into canonical coordinates.
- A DEBUG launch argument `-dumpReports` that prints the queue, to inspect payloads without a server.

**Phase 3: server and upload**
- New `Server/` folder (Worker, `wrangler.toml`, D1 schema migrations, R2 binding, validation, cron rollups), or a separate repo (open question).
- `App/Statistics/ReportUploader.swift` (new): batching, gzip, backoff, config fetch, background-task wrapper.
- `App/Root/RootView.swift` / app entry: trigger uploads at launch and on going to the background.
- Privacy policy page, App Store privacy label update (needs the user, in App Store Connect), Changelog entry.
- Roll out to TestFlight first and watch volume and payload validity before the App Store.

**Phase 4: attribution and analysis**
- `Engine/Sources/SudokuCore/Attribution.swift` (new): replay a log, attribute eliminations, group into player steps, compare with the solver path. Pure engine code, so the device and `sudokugen` share it.
- `App/Statistics/StatsStore.swift`: run attribution in the background before queuing.
- `sudokugen analyze-reports`: offline re-attribution and exports.
- First calibration pass on the rating (analysis 3).

**Phase 5: give it back to players (optional)**
- Crowd stats on the daily result card ("faster than 62% of today's solvers"), from `GET /v1/puzzle`, aggregates only.
- Technique pages showing real-world median times.

## Open questions for the user

1. **Opt-out vs opt-in.** The user asked for opt-out with a Settings toggle. Under GDPR, a rotating pseudonymous ID plus network metadata may still count as personal data, which argues for opt-in in the EU, or at least a clear first-launch notice. The plan does opt-out with a one-time notice. Is that acceptable, or should EU players opt in?
2. **Rotation length.** 10 days fixed per install, as asked, or aligned to a calendar so every ID changes on the same day (even simpler to explain, but windows are shorter for some players)?
3. **Selections in the log.** They're the noisiest part, but they show where players look. Keep them (merged arrow runs), or drop them?
4. **Server code location.** `Server/` in this repo (public, as the app repo is) or a private repo? The Worker holds no secrets either way.
5. **Raw retention.** Keep raw logs indefinitely (IDs nulled after 60 days), or delete raw after N months once rollups exist?
6. **Crowd stats in the app** (phase 5): wanted? It changes the privacy label's purpose to include App Functionality.
7. **Drills and lessons.** Report them, as the plan does (useful for technique timing), or only full games?
8. **Domain.** Which host serves the API (a subdomain of the user's site, or `workers.dev` to start)?
