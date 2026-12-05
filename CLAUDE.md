# Snowdoku: working in this repo

A sudoku app with no ads and no gimmicks, built to *teach* solving techniques. One SwiftUI codebase for iOS 18+, iPadOS and native macOS 15+, on top of a pure-Swift engine.

## Layout

| Path | What |
|---|---|
| `Engine/` | Swift package `SudokuCore` (iOS 16 / macOS 13). Grid, brute-force solver, human-style solver, ~64 techniques, rater, generator, hints, and the board a game is played on (`Play/`: the journal and the entry rules). Also the `sudokugen` CLI and the engine tests. |
| `Engine/Sources/SudokuCore/Techniques/` | One `Strategy` per technique |
| `App/` | SwiftUI app in feature folders: `Root/` (window root, per-window `GameStore`), `Game/` (model, board, pads, hint), `Home/`, `Techniques/`, `Statistics/` (shared `StatsStore`), `Settings/`, `Shared/`. One type per file. A **synced folder**, so new files show up in Xcode automatically. |
| `App/Import/` | Puzzle import: `ImportView` (photo, camera, paste, file, drop, typing; a review grid to fix misreads beside the straightened photo) and the on-device reader. `GridReader` finds the grid (Vision's rectangles, `GridLocator` for straight-on grids from their lines, and a second look inside a flattened outline for a tilted page), straightens it, and has `GridScan` find the real lines, even out each cell's paper, erase the lines and sort each cell's ink into a digit, notes or nothing; the digits then go to Vision's text recognizer as evenly spaced lines of text (a lone digit on a grid reads badly). |
| `App/Resources/Drills.json` | The drill bank: for each technique, up to 20 mid-solve positions whose next move is that technique. Mined offline (see below); the app applies a random `GridTransform` to each drill it serves. |
| `App/Campaign/` | The campaign: `CampaignStep` (a chapter's steps), `CampaignBank` (loads `Campaign.json`), `CampaignProgress` (saved progress, unlocking, picking puzzles), and the path and chapter views. Chapters themselves are defined in the engine (`Engine/Sources/SudokuCore/Campaign.swift`). |
| `App/Lessons/` | Each chapter's lesson (`LessonView`): hand-written text and pictures for every campaign technique (`Technique.writtenLesson`, one file per part: `Technique+Lesson+Notes.swift` and so on; the technique's guide is only a fallback), then a real example in stages. Pictures are `LessonDiagram`s: part of a board with tints, crosses, rings, arrows, marked and removed notes, and chain links (solid strong, dashed weak). The singles pictures come from one fixed solved grid, and their builders (`LessonDiagram+Singles.swift`) work out the crosses and arrows themselves. The rest are schematic, written as short specs ("r2c5=17", `LessonDiagram+Spec.swift`) that show only the notes a pattern needs; each one's deduction was checked by hand, so re-check it after editing. |
| `App/Resources/Campaign.json` | The campaign's puzzles: for each chapter, ~8 per spotlight member, practice, mixed and boss pools, and up to 150 endless. Mined on the cluster by `sudokugen campaign`, picked by `sudokugen campaign-merge` (see below). |
| `Engine/Data/campaign-mined.jsonl.xz` | Every puzzle the campaign miner found (JSON lines, `CampaignPuzzle`), for re-merging or other uses. |
| `App/Resources/Puzzles.tsv` | The puzzle bank: rated puzzles from Beginner 1 to Impossible (at least 500 per level, Impossible 500 in all; ~11,000 lines), one per line (`BankedPuzzle`: givens, hardest technique, total score, step count, technique counts, technique level). New games and dailies come from it with a random `GridTransform`; on-device generation is only the fallback. ~2.7 MB. |
| `App/Resources/Changelog.json` | The in-app What's New (Settings → About): one entry per version, newest first, written before each new version (see Releasing). |
| `Engine/Scripts/select_impossible.py` | Picks new Impossible bank lines from rated `mutate` output (see Topping up Impossible below). |
| `Engine/Data/impossible-puzzles.txt` | 718 puzzles that need forcing chains, found by `sudokugen mutate` (random generation essentially never reaches Impossible). Seeds the forcing drills; good seeds for more Impossible bank puzzles. |
| `App/AppIcon.icon` | The app icon, an Icon Composer package. Its look (`icon.json`) is tuned by hand in Icon Composer; its layer images are drawn by `Design/logo/make_icons.py`, which never overwrites `icon.json`. |
| `Design/logo/` | Logo concepts and the icon generator. |
| `Design/achievements/` | Game Center: `Achievements.tsv` is the achievement list (ids, titles, points, descriptions; designed with the user, so change titles and points only when asked). `make_badges.py` reads it, draws the badge art (`badges/`) and writes `GameCenter.json`, the achievements and leaderboards to configure in App Store Connect (identifiers must match `App/Shared/GameCenter.swift`). |
| `AppTests/` | Unit-test target `SnowdokuTests` (Swift Testing, hosted in the app on the iOS simulator): logic tests of the app's model (`Game`) that drive its methods directly. Seconds instead of minutes, so **prefer them to UI tests for anything that's logic**. Also a synced folder. `ImportTests` reads drawn pictures (`SudokuPicture`) and two real screenshots of the app (`Fixtures/`) with the grid reader. |
| `UITests/` | XCUITest target `SnowdokuUITests` (iOS simulator). Also a synced folder. |
| `project.yml` | XcodeGen spec. `Snowdoku.xcodeproj` is generated from it, and **both are committed**. |

## Ground rules from the user

- **Never hand the user setup steps.** Run tooling yourself. After editing `project.yml`, run `xcodegen generate` and commit the regenerated project. New files under `App/` or `UITests/` need no regeneration. **`project.yml` is the source of truth:** before regenerating, check `git diff Snowdoku.xcodeproj` for settings the user changed in Xcode (signing team, capabilities, build settings) and port them into `project.yml` first, or `xcodegen generate` will wipe them.
- **Always commit and push** (remote: `github.com/snowskeleton/snowdoku`, branch `main`). End commit messages with the `Co-Authored-By` trailer.
- **Prove UI fixes before claiming them.** A guessed fix once shipped broken. For interaction bugs, write or extend a UI test that reproduces the bug, check it fails on the old code, then fix it. Run just that class while iterating, and the full suite in parallel once at the end (see Commands).
- **Overlays, not layout shifts.** Transient UI (hint panel, Finish pill) floats over the controls or pads and never resizes the board. The user explicitly hated an inline banner.
- **Don't hammer the Mac during the day.** The user uses this machine while you work (games included), and has asked twice. `-jobs <cores − 4>` was still too much once the simulator and test runner piled on, so during the day use **at most 4 cores in total**: `xcodebuild -jobs 4`, `swift build -j 4`, `swift test -j 4 --no-parallel` (its `-j` caps only the build; Swift Testing otherwise runs tests on every core), one test worker (no parallel testing), only the test classes a change touches, all under `nice -n 15 taskpolicy -b` (background QoS keeps it on the efficiency cores). Heavy work (the full UI suite, mining, bank rebuilds) goes to the cluster or waits for a run the user designates as overnight. Ask before anything heavier.
- **Ask the user's taste, then commit to it.** v1 decisions are below; don't re-litigate them.

## Commands

```bash
# Engine
swift build -c release --package-path Engine
swift test  -c release --package-path Engine          # ~2 min; soundness tests and the bundled-bank checks are the important ones
Engine/.build/release/sudokugen techniques | solve <81 chars> | rate <puzzles> | stats --count 1000
Engine/.build/release/sudokugen generate --count 50 --difficulty expert   # or --level expert2, or --technique xWing
Engine/.build/release/sudokugen bank-stats    # puzzles per level and daily pool; per tier and technique: how many use it, and have it as hardest

# App (simulators: "iPhone 18 Pro", "iPad Pro 13-inch (M5)"; runtime iOS 27.2)
xcodebuild -project Snowdoku.xcodeproj -scheme Snowdoku -destination 'platform=iOS Simulator,name=iPhone 18 Pro' -derivedDataPath .build/xcode build
xcodebuild -project Snowdoku.xcodeproj -scheme Snowdoku -destination 'platform=macOS' -derivedDataPath .build/xcode build CODE_SIGN_IDENTITY=- CODE_SIGN_ENTITLEMENTS=   # ad-hoc signing can't carry the Game Center entitlement
```

App logic tests (`SnowdokuTests`, ~1 min with the build, the tests themselves well under a second):

```bash
xcodebuild test -project Snowdoku.xcodeproj -scheme Snowdoku -destination 'platform=iOS Simulator,name=iPhone 18 Pro' -derivedDataPath .build/xcode -only-testing:SnowdokuTests
```

UI tests (`SnowdokuUITests`): build once, then run without rebuilding. **While working, run only the classes the change touches** (table below); run the **full suite once per feature**, in parallel, before the commit that finishes it:

```bash
D='platform=iOS Simulator,name=iPhone 18 Pro'
xcodebuild build-for-testing    -project Snowdoku.xcodeproj -scheme Snowdoku -destination "$D" -derivedDataPath .build/xcode -quiet
xcodebuild test-without-building -project Snowdoku.xcodeproj -scheme Snowdoku -destination "$D" -derivedDataPath .build/xcode -only-testing:SnowdokuUITests/HintPanelTests   # repeat -only-testing per class, or /Class/testName
xcodebuild test-without-building -project Snowdoku.xcodeproj -scheme Snowdoku -destination "$D" -derivedDataPath .build/xcode -parallel-testing-enabled YES -parallel-testing-worker-count 5   # full suite, ~7 min (was ~18 serially)
```

Every test launches the app with `XCUIApplication.forTesting()` (`UITests/XCUIApplication+Launch.swift`), which turns animations off (`SnowdokuApp.noAnimations`, DEBUG only), so nothing waits on a transition, and skips the first-launch Smart Entry introduction (`SNOWDOKU_SKIP_INTRO`). Use it for new tests too. Parallel workers are cloned simulators that each get whole classes, so a test must not depend on another class having run first.

| Change touches | Run |
|---|---|
| Board, cell selection, digit entry (`Game/Board/`, `Game/Model/`) | `BoardInputTests`, `DragInputTests`, `LongPressModeTests`, `PointerInputTests`, `TypoProtectionTests`, `SmartEntryTests` |
| Pads, controls, layout (`DigitPads`, `ControlsView`, `ActionKey`, `ModeKey`, `GameInputArea`, `PadLayout`) | `PadLayoutTests`, `WideLayoutTests`, `HintPanelTests`, `BoardInputTests`, `FillOptionsTests` |
| Notes and note style (`NoteNotation`, Fill, `FillControl`) | `NoteNotationTests`, `SmartEntryTests`, `DragInputTests`, `FillOptionsTests` (logic: `FillToggleTests`) |
| Hints (`HintPanel`, `HintEngine` use) | `HintPanelTests`, `TechniqueSearchTests` |
| Finish pill / completion | `AutoCompleteTests` |
| Smart Grid and other settings | the class for that setting (`TypoProtectionTests`, `SmartEntryTests`, `NoteNotationTests`, `PadLayoutTests`) |
| Drills, spotlights, coach card (`DrillPanel`, `CoachPanel`) | `DrillTests`, `SpotlightLessonTests` |
| Campaign and lessons (`Campaign/`, `Lessons/`) | `CampaignTests`, `CampaignSolveTests`, `SpotlightLessonTests` |
| Home, Free Play, saved games, Continue (`Home/`, `Root/`) | `SavedGamesTests`, `PuzzleBankTests`, `CampaignSolveTests`, `TabNavigationTests` |
| Technique library and pages (`Techniques/`) | `TechniqueLibraryTests`, `TechniqueSearchTests`, `DrillTests` |
| Statistics | `TechniqueSkillTests` |
| Puzzle import (`Import/`) | `ImportPuzzleTests` (logic and the reader: `ImportTests`, which take ~40 s for Vision on the simulator) |
| Smart Entry intro and settings page (`Onboarding/`, `SmartEntry*`) | `SmartEntryIntroTests`, `SmartEntryTests` |
| Engine only | none: `swift test` covers it, unless the change alters what the app shows |
| `Game` logic | `SnowdokuTests` (fast); add a UI test only for real gesture or layout behavior |

When unsure, add the neighbouring classes rather than the whole suite; the full run at the end catches the rest.

Updating the drill bank when the solver's order changes (`DrillTests.bundledDrillsStillWork` fails when it does). `merge-drills` re-checks every drill: one whose next move is now a different technique becomes a drill for that technique. So first re-check the existing bank, then mine only the techniques it prints as short:

```bash
G=Engine/.build/release/sudokugen; T=$(mktemp -d)
$G merge-drills App/Resources/Drills.json > $T/rechecked.json           # prints per-technique counts
$G drills --per 20 --minutes 8 --technique xWing,skyscraper > $T/topup.json   # the short ones
$G merge-drills $T/rechecked.json $T/topup.json > App/Resources/Drills.json
```

Re-mining from scratch:

```bash
G=Engine/.build/release/sudokugen; T=$(mktemp -d)
$G drills --per 20 --minutes 8 > $T/random.json                         # everything random puzzles reach
$G drills --per 20 --from Engine/Data/impossible-puzzles.txt > $T/impossible.json   # forcing chains and nets
# more Impossible puzzles: $G mutate --from Engine/Data/impossible-puzzles.txt --minutes 4 --count 400
$G merge-drills $T/random.json $T/impossible.json > App/Resources/Drills.json
```

Building the puzzle bank (`PuzzleBankTests.bundledRatingsStillMatch` fails when an engine change moves any stored rating):

```bash
G=Engine/.build/release/sudokugen; T=$(mktemp -d)
for d in beginner easy medium hard expert master; do $G generate --count 800 --difficulty $d > $T/$d.tsv; done
$G mutate --from Engine/Data/impossible-puzzles.txt --minutes 15 --count 2000 > $T/impossible.txt   # on the cluster
$G bank --per 500 $T/{beginner,easy,medium,hard,expert,master}.tsv $T/impossible.txt > App/Resources/Puzzles.tsv   # ~2 min; rating Impossible puzzles is slow
```

When only ratings drifted, **re-rate in place** instead: `$G bank App/Resources/Puzzles.tsv > $T/p.tsv && mv $T/p.tsv App/Resources/Puzzles.tsv`. `bank` keeps input order within a tier, and a daily picks one of its tier's levels evenly from the seed, then `pool[seed % count]` of that level (`Daily.pick`), drawing only from the first `Daily.poolSize` puzzles of each level (pinned in `Engine/Sources/SudokuCore/PuzzleBank.swift`). So keeping lines in order and only appending keeps past and future dailies the same. A puzzle that changes level, or a re-mined bank, changes dailies. Dailies never use Impossible (`DailySchedule.difficulty`).

Every tier must keep at least 500 puzzles, for the solve-count achievements, and every level some (`bundledRatingsStillMatch` checks both); keep every level at 500 or more (topped up to 520, so a re-rate has room). A re-rate can move puzzles between levels; check with `$G bank-stats`, then top up the short levels: `$G generate --count 100 --level hard3 > $T/hard3.tsv` (seconds to a minute even for the rarest levels; `--difficulty hard` for a tier), rate with `$G bank $T/*.tsv > $T/rated.tsv`, pick the lines with `python3 Engine/Scripts/select_levels.py App/Resources/Puzzles.tsv 520 $T/rated.tsv > $T/new.tsv` (counts levels as the app does, bumps included; drops duplicates and `GridTransform`s of bank puzzles), append them, and run `$G bank` over the file to regroup it by tier (order within a tier is kept).

Topping up Impossible (random generation essentially never reaches it): run `$G mutate --from <impossible-puzzles.txt plus the bank's Impossible lines> --minutes 15 --count 600` on the cluster, rate the output with `$G bank`, and append the Impossible lines `python3 Engine/Scripts/select_impossible.py App/Resources/Puzzles.tsv <how many> <rated files>` picks: no duplicates, nothing that is a `GridTransform` of any bank puzzle, and fresh solution grids first (mutate keeps the seed's grid). It takes a few minutes, so run it on the cluster too. Append their givens to `Engine/Data/impossible-puzzles.txt` too. With 500 Impossible puzzles, `bundledRatingsStillMatch` takes ~18 s, still shorter than the soundness tests it runs beside.

Building the campaign (`CampaignTests.bundledCampaignStillWorks` fails when an engine change moves a stored use count or makes a puzzle stop needing its technique). Mining is slow (hours per chapter for the rare patterns), so run it on many cores, one process per machine, each with a share of the chapters:

```bash
G=Engine/.build/release/sudokugen; T=$(mktemp -d)
$G campaign --chapter xWing,swordfish --minutes 100 --iterations 300 --bank App/Resources/Puzzles.tsv --drills App/Resources/Drills.json > $T/a.jsonl   # all kinds; --kind boss,endless for some
xz -dc Engine/Data/campaign-mined.jsonl.xz > $T/old.jsonl
$G campaign-merge $T/*.jsonl > App/Resources/Campaign.json             # prints each chapter's pool sizes and best use counts
```

With `--drills`, each spotlight climbs from puzzles that use its own technique (bank lines and drill givens), which rare members (UR Type 6, Hidden Rectangle) need. Some spotlights are out of reach from givens (UR Type 5, the Avoidable Rectangles, Sue de Coq, Franken Fish): `campaign-cuts` instead walks the solves of puzzles that use the technique and cuts a mid-solve start just before a use, where singles plus the technique finish the puzzle. Feed it more such puzzles with `generate --technique`, rated by `bank`:

```bash
$G generate --count 400 --technique uniqueRectangle5 > $T/u5.tsv && $G bank $T/u5.tsv > $T/u5r.tsv
$G campaign-cuts --member uniqueRectangle5 --bank $T/u5r.tsv --drills App/Resources/Drills.json > $T/cuts.jsonl
```

`campaign-merge` drops puzzles over 28 clues (except the Full House chapter, which can't be solved with fewer), prefers a fresh solution grid for each puzzle in a chapter (unless a reused grid gives a higher use count), and lets endless reuse a chapter's practice and boss puzzles. A kind with no puzzles is simply skipped in the app.

Checking how often techniques come up, and whether our detectors miss instances:

```bash
Engine/.build/release/sudokugen census --min hard App/Resources/Puzzles.tsv   # ~2 min
Engine/Tools/hodoku-compare.sh [--min hard] [--limit N] [--examples N]       # ~15 min for Hard+
Engine/Tools/hodoku-compare.sh --ratings                                    # bank tiers vs HoDoKu's levels, ~1 min
```

`census` walks the solver's path and, at each position whose next move isn't a single, counts per technique whether it applies (avail), removes something no easier technique does (novel), and is picked (chosen). Available but never novel means fully covered by easier techniques (Hidden Quad, the Jellyfish family): rare by structure, not by ranking. Novel but rarely chosen means the order starves it.

`hodoku-compare.sh` fetches HoDoKu 2.2.0 into `.build/hodoku` (checksum-pinned; run as a separate program, so the GPL doesn't reach us), exports the same positions in HoDoKu's library format, runs its Find All Steps, and compares removals per technique. The **MISSED** column is the one that matters: HoDoKu removes a candidate that no technique of ours in the same family does (families absorb naming differences such as Skyscraper vs Turbot Fish, Locked vs Naked Pair). The soundness tests catch wrong eliminations; this catches missed ones. Known, deliberate gaps: chains have no length limit (long ones cost extra in the total score, `Step.score`, and count at a higher level, `Step.level`); HoDoKu has no WXYZ-Wing, and its Find All Steps never reports Kraken Fish. Treat HoDoKu as the more experienced opinion, not just an oracle: where it differs by design (its defaults, order, what it leaves out), weigh changing ours. Open findings are in `TODO.md`.

Some techniques never come up as the *next* move, because an easier technique always finds the same thing first (see the drill counts `merge-drills` prints). They have no drills, and their pages hide the drill button.

Build both iOS and macOS after app changes, since the code must stay platform-neutral. Use `#if os(iOS)` only for the rare platform-specific bit.

### Looking at the app

You can't tap the simulator directly. Use the DEBUG-only launch arguments (`GameStore.applyDebugArguments` in `App/Root/GameStore.swift`), then screenshot:

```bash
SIM="iPhone 18 Pro"; xcrun simctl boot "$SIM" 2>/dev/null
xcrun simctl install "$SIM" .build/xcode/Build/Products/Debug-iphonesimulator/Snowdoku.app
xcrun simctl terminate "$SIM" net.snowskeleton.snowdoku 2>/dev/null
xcrun simctl launch "$SIM" net.snowskeleton.snowdoku -demo hard 3     # see the arguments below
sleep 5; xcrun simctl io "$SIM" screenshot <scratchpad>/shot.png
```

- `-demo <difficulty> [hintLevel]`: generate a game, fill notes, select a cell, and optionally advance the hint (0 = nudge … 4 = answer)
- `-arm <digit>`: with `-demo`, arm a big digit (digit-first mode)
- `-puzzle <81 chars>`: start a specific puzzle (no generation wait; UI tests use this)
- `-prefill <n> [-wrong] [-leaveOnes]`: with `-puzzle`, fill all but the last n empty cells from the solution, optionally with one wrong value; `-leaveOnes` leaves cells whose answer is 1 instead, so a test that tries digits in order solves at once; `-allNotes`: with `-puzzle`, notes every digit in every empty cell (to see clashing notes drawn red)
- `-technique <technique> [-startDrill]`: open that technique's page, optionally pressing its drill button a second later; `-techniquesTab` / `-statsTab`: open the library or Statistics tab; `-whatsNew`: open Settings and the What's New sheet; `-smartEntryPage [bottom]`: open the Smart Entry tutorial page, optionally scrolled to its last demo; `-smartEntryIntro`: show the first-launch introduction even if seen
- `-drill <technique> [-hint level]`: start a drill from the bundled bank (raw technique name, e.g. `xWing`), optionally advancing the hint
- `-campaign <chapterId> <stepKey>`: start a campaign step (`lesson0`, `spotlight0`, `context1`, `mixed0`, `drills`, `boss`, `endless`); works with `-prefill`
- `-campaignPath [chapterId]`: open the campaign path, or a chapter's page
- `-lesson <chapterId> [-lessonBlock <n>]`: open a chapter's lesson, optionally scrolled to its lead technique's nth block
- `-importPage`: open the import screen; `-importImage <path>`: open it and read an image file at once
- `-dumpLessons`: render every lesson picture with its caption to PNGs in the app's temporary folder (`xcrun simctl get_app_container <sim> net.snowskeleton.snowdoku data` + `/tmp/lessons`), for reviewing them all at once
- `-campaignDone <n>`: the first n chapters finished; `-campaignUndo <chapterId>` then marks one unplayed; `-resetCampaign` clears progress; `-resetGames` clears saved games and what Continue resumes

**Move log** (DEBUG builds on the Mac and in the simulator; never in TestFlight or the App Store): every action on the game on screen is written live, one JSON line each, to `~/Library/Logs/Snowdoku/MoveLogs/` on the Mac (allowed by `Snowdoku-Debug.entitlements`, the Debug configuration's entitlements) or the simulator app's `Library/Application Support/MoveLogs/`. `latest.jsonl` links to the game played last. The first line has the whole `GameRecord` and the settings; each later line has `op`, `args` (cells as indexes 0–80) and the `state` after it (cells named `r1c1`). `-replay <file> [-replaySteps n]` plays one back (a bare name is read from MoveLogs) and writes `replay-report.txt` there, listing every move whose state doesn't match the log. A new input method on `Game` needs `let t = trace("name", [...]); defer { t.end() }` and a case in `GameStore+Replay.swift`. Logs from before the journal still replay (`legacyJournal` starts one from their old board fields). To check a refactor of input or board logic, replay the real logs on a build of the old code and of the new, and compare the reports: identical replay states mean identical behavior, even where both differ from an old log.

UI tests find cells by accessibility label `Row r, column c, …` (spotlit cells end with `, in focus`) and big pad digits by a label that starts with `"<d>,"`.

## Releasing (TestFlight and App Store)

The version is `MARKETING_VERSION` (e.g. `0.1`) and the build number is `CURRENT_PROJECT_VERSION`, both in `project.yml`. App Store Connect calls the version a "TestFlight version" (pre-release version) and files each build under the one matching its `MARKETING_VERSION`.

- **Build numbers** go up by one for every build uploaded, are never reused and **never reset**, not even for a new version. Bump them without asking. They're bumped by hand, as part of an upload, not by a build script, so only builds worth testing get numbers.
- **Versions**: **always ask the user before changing `MARKETING_VERSION`**, for TestFlight or for an App Store release. **Before starting a new version** (and before an App Store release, so the entry ships with it), write or update the outgoing version's entry in `App/Resources/Changelog.json`, the in-app What's New (Settings → About). It's a separate piece of writing, not the build notes pasted together: one entry per version, newest first, summing up all of the version's builds for players (read the `build-*` tag bodies of that version: `git tag -l 'build-*' --format='%(refname:short)%0a%(contents:body)'`). Keep it to the changes a player would notice, a few short lines, run through the humanizer skill. Commit it as part of the next build.
- **Tags**: every uploaded build gets an annotated tag `build-<N>` (e.g. `build-4`) on the commit it was built from. The build that ships to the App Store also gets `v<version>` (e.g. `v1.0`) on the same commit. Push tags right after creating them.

Each TestFlight build goes through **GitHub Actions** (`.github/workflows/testflight.yml`):

1. Start from a clean, pushed `main`. Bump `CURRENT_PROJECT_VERSION` in `project.yml` to one more than the highest build in App Store Connect (`asc GET '/v1/builds?filter[app]=<app id>&sort=-version&limit=1'`, see the app-store-connect skill), run `xcodegen generate`, and commit and push the bump.
2. Write the **What to Test** notes for testers. Gather what changed since the previous build: `git log build-<N-1>..HEAD --no-merges` and the PRs merged since then (`gh pr list --state merged --search "merged:>=<date of build-<N-1>>"`). Write two short lists headed `New:` (what was added or changed since build N-1, in player terms) and `Please test:` (what to try). The workflow relies on those two headers. Leave out engine, tooling and data work players can't see, and keep each line short and plain. Then run the text through the **humanizer** skill (embedded mode). If the build has no player-visible changes, say so in one line under `New:`. Write only this build's changes: the workflow (`compose_notes.py`) appends the `New:` lines of every earlier build of the same major version (all 0.x builds, starting over at 1.0) for testers who skip builds, dropping the oldest to stay under TestFlight's 4000 characters.
3. Tag `build-<N>` on the bump commit with the notes as the tag message: subject `TestFlight build <N> (<version>)`, a blank line, then the notes (`git tag -a build-<N> -F <file>`). Push the tag. That starts the workflow (`gh run list --workflow testflight.yml -L 1` for its link). Tags can't be moved, so get the notes right first. To fix notes on a build already uploaded, run `.github/scripts/whats-new.sh <build id> <file>` with the API key variables (see the script).
4. The workflow checks the tag (on `main`, N equals `CURRENT_PROJECT_VERSION`), archives for iOS on the `xcode-27` runner, uploads, waits for processing, sets What to Test from the composed notes (`compose_notes.py`, `whats-new.sh`), adds the external group and submits for beta review (`.github/scripts/testflight.sh`). Each fresh runner's archive makes a development certificate ("Created via API"), which the account caps; the workflow revokes those before archiving and at the end (`.github/scripts/revoke-dev-certs.sh`), so a local build signed with the Admin key flags loses its certificate at the next CI run too, which is harmless. Watch it with `gh run watch <id> --exit-status` in the background and report how it ended.

How it's locked down: the Admin API key (`ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_PRIVATE_KEY`) exists only as secrets of the `app-store` environment, which accepts deployments only from `build-*` tags. It has no approval step: the user dropped it on purpose, as the only writer to the repo, and isn't worried about the key. The ruleset "Shipped build tags" keeps `build-*` and `v*` tags from being moved or deleted, so a mistaken build gets the next number, never a re-tag. The workflow has a read-only token and pins its actions by commit SHA. Don't loosen any of this, or add another workflow that uses the environment, without asking.

**Fallback without CI** (the runner can't build, or Xcode needs a version the runner lacks), from step 2 on:

1. Archive **for iOS** (`-destination 'generic/platform=iOS'`; Xcode archives for whatever destination is selected, and a Mac archive lands in TestFlight's macOS section, not the iOS list), then export and upload with `ExportOptions.plist`. The archive can authenticate with the App Store Connect API key (flags in the app-store-connect skill; keep the key IDs out of this public repo), but the **export must not**: distribution uses a cloud-managed certificate, which the App Manager key may not use ("Cloud signing permission error"). Without the key flags, xcodebuild signs and uploads with the Apple ID signed in to Xcode, which works:
   ```bash
   xcodebuild archive -project Snowdoku.xcodeproj -scheme Snowdoku -destination 'generic/platform=iOS' -archivePath .build/release/Snowdoku-iOS.xcarchive -allowProvisioningUpdates
   xcodebuild -exportArchive -archivePath .build/release/Snowdoku-iOS.xcarchive -exportOptionsPlist ExportOptions.plist -exportPath .build/release/export -allowProvisioningUpdates
   ```
2. Write the notes and tag `build-<N>` as in steps 2 and 3 above, and push the tag. That also starts the workflow: cancel its run (`gh run cancel <id>`) so it can't upload the same build again.
3. Wait for processing (`processingState` `VALID`). It usually takes only a minute or two, so check back every so often (a background loop polling every 30 s or so) and carry on as soon as it's done. The build joins the TestFlight version matching `MARKETING_VERSION` on its own, or a new one if that version is new (only after the user agreed to the new version). The internal group "All Users" gets every build automatically. Set What to Test with `.github/scripts/whats-new.sh`. For external testers, add the build to "All Users - External" (`POST /v1/builds/<id>/relationships/betaGroups`), then submit it for beta app review (`POST /v1/betaAppReviewSubmissions` with the build). Adding it to the group alone doesn't submit it. A version that has already passed review is approved at once (`externalBuildState` goes to `IN_BETA_TESTING`). The user approved both steps as part of this process.

An App Store release follows the same steps for its build, adds the `v<version>` tag, and asks the user before submitting for review or releasing (see the app-store-connect skill).

## Engine architecture

- `BruteForce`: bitmask backtracking for uniqueness checks, solutions and random filled grids.
- `Level` (`Level.swift`): 21 numbered levels inside the tiers (Beginner 1–2, Easy 1–3, Medium 1–4, Hard 1–4, Expert 1–4, Master 1–3) plus Impossible, each adding at most three techniques (variants count as one) to everything below. `Technique.level` places a technique; `Technique.rank` (Comparable) is teaching order, used for "easiest first" everywhere. `Technique.score` only feeds the total score.
- `HumanSolver`: starts at Beginner 1 and moves up a level only when stuck, to the easiest level with a move (`nextStep(_:level:limit:)`; `solve` keeps the level reached). Within the levels reached, it tries strategies in its own solve order (`allStrategies`, after HoDoKu's: quads and basic fish before the single-digit patterns, finned fish after the wings and uniqueness). So a solve uses the smallest technique set that solves the puzzle. Each `Strategy` emits exactly one `Technique`. Strategies with `ranked == true` (chains) collect every step and present the simplest (`complexity`) that fits the level: a chain counts at its own `Step.level` (Master 1 once its `Step.score`, the technique's score plus 10 per link beyond 9, reaches 300; Master 3 at 400).
- `Step`: technique, placements, eliminations, houses, highlights (with roles), chain links, explanation. Hints, highlighting and explanations all come from it.
- `Rater`: a puzzle's technique level (`Rating.techniqueLevel`, stored in bank lines) is the highest `Step.level` of the solve, which is the smallest level that solves it. The total is the sum of `Step.score`; a solve whose total is over its tier's `Difficulty.maxScore` (≈ 98th percentile) goes up one tier, as in HoDoKu, to that tier's first level (`Rating.level`, `isBumped`). Master is never bumped to Impossible. `rate(_:solution:ifIn:)` takes a tier or a level and stops early on puzzles that overshoot.
- Forcing chains and nets use **tabling** (`Techniques/Tabling.swift`, HoDoKu's method): an `ImplicationTable` per assumed literal records every consequence with its premises, so steps show their chains (`Step.links`, "r1c1=5 → r1c3≠5 → …"). Chain mode follows only the position's strong/weak links; net mode allows multi-premise steps (a cell emptied by several chains). The old locked-candidates-and-pairs net is kept as a final fallback.
- `Generator`: random grid → remove clues while the solution stays unique (optional `Symmetry`) → rate. `GridTransform` (relabel digits, shuffle rows/columns within bands, transpose) preserves the rating exactly. `Daily.seed` + `Daily.pick` choose the day's bank puzzle and transform deterministically with no server.
- `BankedPuzzle` (`PuzzleBank.swift`): one bank line, parsed without re-rating; `generated(transform)` solves it for play.
- `HintEngine`: wrong values first, then removed-correct notes, then the next step from the player's own notes. `Step.hintText(level)` gives nudge → technique → region → pattern → answer.
- The engine is built with `-O` even in Debug (`Engine/Package.swift`) because generation is hot code.

### The board and its history (`Engine/Sources/SudokuCore/Play/`)

A game's board is a `Journal`: the starting position (givens, or a drill or campaign game's mid-solve digits and notes) plus every entry since, append-only. An entry is an `Action` (one undo step: its `source` — player, hint, auto-complete, debug — its `Command`, and a `Change` per cell with a `cause`: direct, auto-removed peer note, Smart Entry, Fill), or an undo, redo, rewind, hint shown or mistake counted. The *timeline* is the actions undo hasn't taken back; the board (`values`, `notes`, `styles`) is the start plus the timeline up to the cursor, refolded on undo and redo. Everything the rules need to know about the past is worked out there too: `everNoted`, `ruledOut` and `declined` (Smart Entry), `fillOwned` / `refillable` (Fill's toggle), `justNoted`, `latestPlacement`. Mistakes and hints are counted over the whole journal, so undo never lowers them. A new action drops what was undone; a rewind (the wrong-digits hint) can't be redone.

`BoardRules.resolve` is the only place board changes are worked out: a `Command` plus the journal and the player's settings give the changes (placements take their notes and peers' copies, a note press on a digit Smart Entry proves becomes the digit and one on its own digit declines it, Fill resolves to Fill All, Unfill or Fill after Unfill), a refusal (typo protection) or an undo (re-entering the digit just placed). Hints and auto-complete build their actions with the same `BoardEdit`. In the app, `Game.perform` resolves and commits a command, then `react` handles what follows (mistakes, flashes, first-digit run, drill and completion checks, move tracking). Never write the board any other way. A new rule about entry goes in `BoardRules` (tested by `JournalTests`), and anything the rules need to remember goes in the journal's fold, not a field on `Game`.

Saved games (`GameRecord.journal`, UserDefaults key `savedGames.v2`) store the journal compactly: an entry is one line of text, a change 4 bytes. During the beta, changing the format means a new key, and old saves are dropped, not converted.

### Adding a technique

1. Add a case to `Technique` with `name`, `score` (what a use adds to the total), `summary`, and `assumesUniqueness` if relevant, and put it in a level's `Level.newTechniques`.
2. Write a `Strategy` in `Techniques/` that emits only that technique. Explanations go in plain English, with eliminations via `describeEliminations`.
3. Register it in `HumanSolver.allStrategies`, at its place in the solve order.
4. Run `swift test`. `SoundnessTests` check that every step (in find-all mode too) never removes a solution digit, which is how unsound logic gets caught. Then run `sudokugen stats` to see how often it fires.

HoDoKu (GPL, Java) is a design reference only: read it for ideas, but never translate its code, or the app would have to be GPL. Deliberately not implemented: Exocet, MSLS, SK-loops (rare; forcing nets cover them), templates, Whale/Leviathan fish, and HoDoKu's "dual" kite/empty rectangle (two ordinary steps in one; the solver always finds the first half alone). The Easter Monster still ends with a trial-and-error step.

## App behavior (v1 decisions)

- Input: by default one pad with a Digits / Notes / Center switch beside it (`PadLayout`, `Game.padMode`; N steps through it on a keyboard). Settings → Number pad offers instead two pads, big (values) and small (notes), laid out as two 3×3 grids, or single rows when wide. The default is `PadLayout.standard`; `@AppStorage` stores only a player's own pick, so changing the default never overrides one. UI tests pass `-padLayout` explicitly. To change a default for everyone, picks included (beta only), add a step to `Prefs.migrate()`, which clears the key once per install. Center notes are drawn centered in the cell: each cell has one set of notes, drawn the way its last-added note was entered (`NoteKind`: grid, center or auto; `CellState.style` in the journal, saved and undoable). What a digit enters, a value or a note and in which style, is decided in one place: `EntryInterpreter.mode(for:in:)` maps a `KeySource` (main pad, notes pad, keyboard with or without Shift) and the layout, pad mode, Smart pad and notation to an `EntryMode`. Pads and keys pass that mode to `Game.tapDigit(_:mode:)`; an `ArmedDigit` is a digit and a mode. Table-tested in `EntryInterpreterTests`. Settings → Smart Grid → Note style (Manual / Auto, default Auto: `NoteNotation.standard`) sets the kind for the two-pad notes pad, Shift and Fill: Manual is the grid; Auto centers a cell's notes while it has three or fewer and uses the grid from four. With Auto, the one pad's switch is Digits / Notes only (`PadMode.shown`): one notes key, drawn as the centered key, entering Auto notes. With a cell selected, a digit enters it; entering a **big** digit then clears the selection, while notes keep it. With no selection, tapping a digit **arms** it, and tapping cells applies it; tap it again or press Esc to disarm.
- Settings: the main page has Mistakes (what wrong digits show, and **Show mistakes in notes**, `showNoteMistakes`, default on like the Rule conflicts default: a note whose digit is already placed among its cell's peers is drawn red, `BoardRules.clashingNotes` in `BoardContext`; never checked against the solution; off with mistakes Off), Number pad (layout), a link to **Smart Grid** (`SmartGridView`), Mouse and trackpad (iPad and Mac), Display and About. Smart Grid holds Notes (note style), Typo protection, Assistance, Auto-complete and Entry. The macOS Settings scene wraps `SettingsView` in a `NavigationStack` so the link works there. `@AppStorage` keys didn't change when settings moved.
- **Smart Entry** (Smart Grid → Entry, `smartEntry`, default on): one button for notes and digits, like one-pedal driving, so a player can stay in Notes the whole game. A note press on a digit the board and the player's own eliminations **prove** enters it as a digit, noted or not (`BoardRules.proves` → `SmartEntry.isProven`; one undo step, cause `.smartEntry`): every other digit is crossed out of the cell, or every other empty cell of a row, column or box has the digit crossed out. Crossed out means ruled out by the board (a placed digit among its peers, or the moves on top of them, pointing and claiming, naked and hidden pairs: `SmartEntry.boardCandidates`; a pair counts only once the player has noted it, a naked pair as exactly those two notes in both cells, a hidden pair as both digits noted in both cells and in no other cell of the house, so Smart Entry never uses a pair the player hasn't found) or ruled out by the player. Smart Entry goes by the player's markings: a press on a digit not noted in the cell only adds the note (the next press can enter it), unless the page's "Digits you haven't noted" is on (`.unnotedSingles`, default off), which lets it enter a naked or hidden single the board forces; the player's own eliminations count only for a noted digit (a lone note the player wrote as a reminder never enters): `Journal.ruledOut`, worked out from the timeline, holds the notes each cell lost to an elimination (the player removing it, a placed digit's peer clean-up, a hint's elimination); adding the note back, Erase and Clear All Notes undo it, and Unfill isn't one. A note never written proves nothing, so neither way of noting (a cell at a time, a digit at a time) fires early; a note removed right after it was added is a stray taken back (cause `.takenBack`, `Journal.justNoted`) and rules nothing out, and so is a whole drag back over the notes the previous drag added (a drag amends its own action, so `Game` passes `resolve` the `justNoted` from before it began). Any other press toggles the note. Only the pressed cell, and only on a press: nothing ever fills by itself. Never a digit that clashes with a placed one; it reads the player's eliminations, not the solution, so wrong eliminations enter a wrong digit (counted like a typed one). Pressing the digit on the cell that holds it takes it back out (`BoardRules.decline`, cause `.declined`): right after it went in, the cell's other notes and the peers' copies come back; either way the cell loses the note and the digit is declined there (`Journal.declined`) until the player notes it there again, so the next press only notes it and the one after enters it again. Another digit on a filled cell is refused (it flashes). Covers every single-cell note press (armed notes digit on a cell, notes digit with a cell selected, a number key, Shift-click); right-click only removes (`confirms: false`); real drags and multi-selection edits never enter. With Smart Entry on, a drag or multi-selection that adds a note also skips the cells where the digit is already placed among their peers (`BoardRules.skipsNote`, `Settings.skipClashingNotes`; the page's "Skip notes that break a rule", `smartEntrySkipsClashes`, default on); removing, and single-cell presses, never skip. A drag that never leaves its first cell is a tap that wobbled and acts as one (`Game.endStroke`). Off in drills and lessons; campaign levels have it. Smart Entry's page has a toggle for each thing it may use besides the placed digits (`SmartEntryLogicOption`, keys `smartEntryUses.*`; `SmartEntry.Logic`, passed in `BoardRules.Settings.smartLogic`): the player's crossed-out notes, naked pairs, hidden pairs (on by default), pointing and claiming, and digits not noted (off by default; `SmartEntryLogicOption.defaultOn`). Pointing and claiming, like pairs, count only once the player's notes of the digit in the box or line are exactly the board's spots for it. Settings → Smart Grid → Smart Entry (`SmartEntryView`) also shows three looping demos (`SmartEntryDemo`, drawn from time alone: last of a digit in a row, last note in a cell, tap and hold) and how to take a digit back. The first launch (existing installs too, `smartEntryIntroSeen`) shows `SmartEntryIntroView` over everything: the same examples, a practice row with a simplified rule (`SmartEntryPracticeBoard`), and Start Playing / Turn Off Smart Entry. DEBUG skips it under the screen-opening launch arguments. The developer move log (`MoveLog`) is the way to check it against a real solve. With it on, either pad layout is just its big digits, which enter notes (`Game.usesSmartPad`): no Digits / Notes / Center switch, no notes pad, no long-press mode switch, and a plain number key enters a note. Instead, **tap and hold** enters a digit by hand, whatever Smart Entry would make of a tap (`Game.holdDigit`, a placement like a typed one, mistakes included): hold a cell with a digit armed (iOS, `BoardLongPress`), or hold a key with a cell selected (`Game.holdKey`, `DigitKey`'s long press, which skips the key's own tap). The settings page and the introduction show it (`SmartEntryDemo.hold`, a third practice try that only a hold finishes). Drills and lessons keep the usual pads. Rule tests: engine `SmartEntryTests` and the Smart Entry section of `JournalTests`; logic tests: `AppTests/SmartEntryGameTests.swift`. UI tests start with Smart Entry off and Manual notes (`forTesting()` sets `SNOWDOKU_CLASSIC_PADS`, which registers those defaults); pass `-smartEntry YES` or `-noteNotation auto` to test them.
- Tapping the selected cell deselects it. The board has a single tap handler that maps the location to a cell (don't go back to `.offset` + per-cell gestures, which broke hit-testing).
- Mac keyboard: number = value, Shift+number = note, arrows move, Option+arrow jumps a box, Command+arrow jumps to the edge, Delete erases, H = hint, Cmd+Z / Shift+Cmd+Z = undo/redo.
- Pointer (iPad and Mac, each a Settings toggle): with a digit armed, Shift-click toggles it as a note even when the big digit is armed, and right-click removes that note. Board taps go through `BoardClick` (a UIKit recognizer on iOS, for modifier flags and the secondary button); the Mac reads Shift from `NSEvent` and has right-click only on macOS 26+, where AppKit recognizers can attach to SwiftUI views.
- Highlighting: the selected cell plus its peers, matching digits, and cells whose **notes** contain the highlighted digit (whole-cell tint, bold note).
- Technique library: a segmented control switches between grouping by difficulty (one section per level, "Hard 2") and by category (`TechniqueCategory`, HoDoKu's families; each row shows its level). The choice is remembered.
- Technique pages: summary, a link to the campaign lesson that teaches it ("Learn it step by step"; the hand-written "How it works" guide only for a technique no chapter teaches), a worked example (the bank's first drill, drawn like an answer-level hint), and two practice buttons: a drill ("the next move is X") and a full puzzle that needs it.
- Drills start mid-solve with the solver's own candidates as notes (singles drills have no notes). **Singles drills are spotlit** (`Spotlight` in the engine, `Game.spotlight`): an opening position has many valid singles, so a singles drill names one area (a house, or a naked single's box) and only moves there count. Cells outside are grayed and take no input; a move inside that isn't the answer bounces back (the board is unchanged) with a coach card (`CoachPanel`) naming the clash ("There's already a 5 in row 3"), or saying it's right but a different single or not forced yet. Only wrong digits count as mistakes. The header says what to find, with no timer. Making any instance of the move shows a floating result card (Keep solving / Next drill). Drills don't count toward statistics.
- Controls (Undo, Erase, Fill, Hint) sit above the pads, in wide layouts too; never in the toolbar. The one-pad layout has no controls row: Undo, Fill and Hint are its last column of keys (`ActionKey`), and it has no Erase (tapping a cell's digit again clears it; Delete still works). **Fill** (`FillControl`) is a toggle: a second press takes back the notes it added that the player hasn't touched since (`Journal.fillOwned`; the key reads Unfill meanwhile). A third puts back exactly what Unfill took (`Journal.refillable`), so a note removed in between stays removed. A long press offers Fill All Notes, Clear All Notes and Cancel.
- Hints are progressive, and the panel floats at the bottom of the screen, over the pads. Closing and reopening a hint brings it back at the level the player reached; on an unchanged board that's free (not another hint), and after a change the same step resumes at that level (`Game.lastHint`). A candidate the pattern counts on that the board no longer has (a unique rectangle's missing candidate, `Highlight.Role.ghost`) is drawn as a ghost note: faint, in a dashed outline. Auto-complete ("Finish puzzle" pill) is offered only above Beginner, with no wrong entries, ≤ N empty cells (default 15), and singles finishing the rest.
- Random games run from Beginner 1 to Impossible and come from the bundled bank (`App/Root/PuzzleBank.swift`), so they start instantly. Free Play picks a tier, then a level or "All <tier>" (every level equally likely; `FreePlayLevelsView`; Impossible has no levels and starts at once); each tier keeps one unfinished game. A level with no bank puzzles falls back to on-device generation; Impossible is offered only when the bank has some. Hints work at the puzzle's technique level. Statistics and achievements stay per tier. Dailies come from the bank too, from all of a tier's levels evenly. Daily days are UTC (`DailySchedule`), so everyone gets the same puzzle at the same moment.
- **Game Center** (`App/Shared/GameCenter.swift`): signs in quietly at launch (skipped under the DEBUG launch arguments), re-reports everything from local progress after sign-in. Achievements (60, 728 points): one per campaign part and the whole campaign; the first daily and 7/30/365-day streaks; a first solve at every tier, every tier from Beginner to Master, and 10/50/100/250/500 solves per tier from Easy up (Free Play and dailies, from `Stats.completed`); a drill of every technique with drills (`Stats.drilled`); and nine hidden ones for placing every missing copy of one digit before any other digit, note or hint, awarded the moment the last copy goes in (`FirstDigitRun`, `Stats.digitsFirst`; Free Play and dailies). Progress achievements report a percentage, so Game Center shows their progress bars. Leaderboards: a recurring daily time (no-hint solves only) and the longest daily streak. On iOS/macOS 26, Game Center activities open a chapter or today's daily (`GameActivityListener`); the daily challenge needs no code. The access point shows on the Play home. Nothing depends on it.
- Accessibility: basic labels and Dynamic Type only. A full VoiceOver mode was explicitly deferred.

- **Play tab:** Continue (resumes the unfinished campaign level, free-play game or imported puzzle, or starts the next campaign step / another game of the last level), Daily, Campaign, Free Play (tiers, then levels), Import a Puzzle. `LastActivity` remembers which. Navigation is a `NavigationStack` path of `PlayRoute`s.
- **Puzzle import** (`ImportView`): from the camera (iOS), the photo library, the clipboard (the system Paste button, which asks no permission and greys out when there's nothing to paste; Command-V on the Mac and iPadOS 27+), a file, drag and drop, or typed in. Reading happens on the device. The review grid tints cells the reader wasn't sure of orange, marks clashes red, and shows the straightened photo beside it (wide) or behind a Grid/Photo switch; Play is enabled once the grid has exactly one solution, and rates it like any puzzle. Colored digits among black ones are another app's entries and are left out (shown faintly, with Put Back); small digits are notes and ignored. An imported game has its own slot (`GameSlot.imported`, title "Imported"), so it never replaces a Free Play game, and counts toward statistics like Free Play. Playing replaces the import screen, so leaving the board goes Home.
- **Campaign:** 36 chapters (`CampaignChapter.all`), singles to forcing nets: every technique below Impossible. Its seven parts line up with the tiers (part 3 teaches everything Medium uses, part 4 Hard, …; `CampaignChapter.tier(ofPart:)`, checked by `CampaignTests.partsCoverTheirTiers`), and the path shows each part's tier. Every chapter and step is open from the start, so a player can jump to any lesson; progress only marks what's done, and each chapter marks its next unfinished step "Up next" (`CampaignProgress.upNext`, also where Continue goes). The four singles chapters open with two **lesson rounds** for players who have never played (`CampaignStep.lesson`, `CampaignChapter.lessonLevels`): short untimed questions, each a drill position with a spotlight that fades from exact ("Where does the 5 go in this box?" with the 5 armed, or "Which digit fits in this cell?" with the cell selected, plus a one-line intro card) through one area and one digit to the whole board. Their drill round uses area spotlights. Each chapter: a lesson (`LessonView`, inside the campaign: it never links out, and ends with a Play button for the Up next step; technique pages link back to it), a spotlight per family member (at least 2, solvable with only singles plus that technique), practice ×2, mixed ×2 (needs two earlier techniques), a drill round (5 clean drills: no hint, no mistake, within a time limit by tier), a boss, and endless. A puzzle counts only if solved without hints, otherwise the player gets another from the same pool. Beating the boss finishes the chapter (the skip). Hints and the use counter in campaign games use the step's allowed techniques only. Campaign games don't count toward statistics.

## Roadmap / known gaps

Open setup work and data gaps (Game Center configuration, thin campaign pools) are tracked in `TODO.md`.

- Technique training: a "how you could have spotted this" replay. (Drills and the long-form guides with a worked example exist: `Technique+Guide.swift`, `DrillBank`, `TechniqueExample`.)
- Draw chain links on the board (`Step.links` exists but isn't rendered).
- iPad and Mac layout polish, an accent color (no asset catalog yet), dark mode check.
