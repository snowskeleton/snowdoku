# TODO

## Rework Note style (the user's request, Dec 18, 2026)

Settings → Entry → Note style doesn't work quite the way the user wants. It should be smarter, e.g. note a pair as a pair rather than going by how many notes a cell has. Ask the user for the design before changing it. (Solving method and the Keys section are hidden on that page for now, commented out in `EntrySettingsView`.)

## Ads: before release (needs your Google and Apple accounts)

The banner code is done (`App/Shared/Ads.swift`, `App/Game/AdBanner.swift`). Release builds use the real IDs; Debug builds use Google's test IDs.

- [x] **AdMob account** at admob.google.com. Still check that payment and tax info are filled in.
- [x] **Add the app** in AdMob (iOS, linked to the App Store listing) and create one **Banner** ad unit. Send Claude the app ID (`ca-app-pub-…~…`) and the unit ID (`ca-app-pub-…/…`); they go in `project.yml` (`GAD_APP_ID`, `AD_BANNER_UNIT_ID`).
- [x] **AdMob → Privacy & messaging:** the European regulations (GDPR) message for Snowdoku is published (since Dec 7, 2026): Consent and Manage options, English plus 31 languages.
- [x] **app-ads.txt:** served at https://snowskeleton.github.io/app-ads.txt (repo `snowskeleton/snowskeleton.github.io`, GitHub Pages), which is the App Store listing's Marketing URL (Dec 7, 2026). The Support URL is this repo's Issues. Still to do: in AdMob → Apps → app-ads.txt, check that AdMob verified it (it crawls only after the App Store listing is live).
- [x] **App Store Connect → App Privacy:** add the data Google collects (identifiers, usage data, coarse location, used for third-party advertising and tracking). The API can't edit these answers.
- [x] **Check on a real device** on a network without an ad-blocking DNS (the home network blocks Google's ad hosts).

## Ad income and Apple Ads (0.3)

The app sends RevenueCat Apple's install token (`Plus.start`) and each banner's income (its AdMob adapter, `App/Game/AdBanner.swift`). These are switched on by hand:

- [x] **RevenueCat → Integrations → Apple AdServices:** add it. For an Apple Ads Advanced account, also Sign in with Apple in its Advanced section, or campaign names are missing.
- [ ] **RevenueCat → Ads:** opted in (Dec 24, 2026). Still to do: show and tap a test banner in a Debug build on a network that doesn't block ads, then Mark verified.
- [x] **AdMob → Settings:** turned on Impression-level ad revenue.
- [ ] **App Store Connect → App Privacy:** check that Advertising Data is listed with the purpose Analytics, before 0.3 goes to review.

## App Store releases (iOS)

- **0.1:** build 22, tagged `v0.1`, released Dec 2026.
- **0.2:** build 30, tagged `v0.2`, submitted and released Dec 22, 2026, with both Snowdoku Plus subscriptions (approved). `main` is on it; `dev` is on 0.3.
- [ ] **AdMob:** check that AdMob → Apps → app-ads.txt shows the file as verified (it crawls only once the listing is live).

## Mac App Store release

Every build and release is for iOS and macOS from now on (Dec 22, 2026; see CLAUDE.md → Releasing). The nightly uploads both. Mac build 30 (0.2) is in TestFlight and waiting for its first beta review. The macOS 0.2 App Store version is a draft with build 30, the listing text (no ads, subscription or camera), Mac review notes and screenshots.

- [x] **Mac screenshots** (Dec 22, 2026): the ten scenes, 2880×1800, on the macOS 0.2 version (`capture-mac.sh`, `upload.py mac`). In shots 1, 2, 3 and 7 the hint or guide panel covers the lower rows of keys, with the key tops showing around it (the same overlap as the Duo in landscape), and on shot 6 the line above the technique's details is cut off under the toolbar. That's how the app looks today; retake them once the layout is fixed.
- [x] **Submitted macOS 0.2** for review (Dec 22, 2026), build 30, released automatically once approved. A new App Store version needs Game Center turned on before it can be submitted (`POST /v1/gameCenterAppVersions` with the version), or App Review refuses the build (`BUILD_INDICATES_GAME_CENTER_ENABLED`). Once it's live, Mac versions follow iOS: the same version and build, submitted together.

## Ad groups (experiment)

Built Dec 29, 2026 (`Docs/ad-groups.md`):

- [x] **AdMob:** the **Interstitial** unit, in `project.yml` (`AD_INTERSTITIAL_UNIT_ID`, Release).
- [x] On a phone off the home network, Debug build, Settings → Ad group → More: see a full-screen ad after a finished puzzle and check the next puzzle's clock starts at 0.
- [ ] With the release that ships it: update the App Store review notes, which mention only the banner.

## Snowdoku Plus

Shipped in 0.2 (Dec 22, 2026); both subscriptions are approved. It was hidden in 0.1 (`Plus.isOffered`) and turned back on for 0.2.

The subscription code is done (`App/Shared/Plus.swift`, `App/Settings/PlusView.swift`). Set up Dec 7, 2026: App Store Connect group **Snowdoku Plus** with `net.snowskeleton.snowdoku.plus.monthly` ($2.00, id 6844351363) and `.yearly` ($20.00, id 6844351430), both Ready to Submit with a review screenshot; RevenueCat project **Snowdoku** (`proj36432561`), app `app69a5677833`, entitlement `plus`, offering `default` (`$rc_monthly`, `$rc_annual`). Claude's RevenueCat helper: `~/.claude/skills/revenuecat/rc` (developer key in `~/.revenuecat/secret_key`).

- [x] **In-App Purchase key in RevenueCat:** App Store Connect → Users and Access → Integrations → In-App Purchase → generate a key, then upload the `.p8` with its key ID and issuer ID in RevenueCat → Snowdoku → Apps → Snowdoku (App Store). RevenueCat can't verify real purchases without it.
- [x] **App Store Server Notifications:** copy the URL from that RevenueCat app page into App Store Connect → App Information → App Store Server Notifications (production and sandbox), so renewals and cancellations reach RevenueCat right away.
- [x] **Paid Apps Agreement** active in App Store Connect → Business (with banking and tax), or the App Store won't sell the subscriptions.
- [x] **Listing text** (Dec 8, 2026): description with the Terms of Use and privacy links, keywords, promotional text and App Review notes saved to the 0.1 draft. App Review contact is filled in.
- [x] **First submission:** both subscriptions went to review with the 0.2 version (ticked on the version page; the API refuses this with `FIRST_SUBSCRIPTION_MUST_BE_SUBMITTED_ON_VERSION`) and were approved with it.
- [x] **App Store Connect → App Privacy:** add Purchases → Purchase History (app functionality, not tracking) for RevenueCat, alongside the ads' answers.
- [x] **Try a sandbox purchase** on a device with a sandbox account (Settings → Developer → Sandbox Apple Account): bought on Dec 8, 2026, and the banner disappeared. A sandbox account must belong to this team; one from another team gets "not authorized".
- [x] **Lapse:** cancel in the sandbox (renewals run fast there) and check the banner comes back after it expires and the app is relaunched.
- [x] **Restore:** delete and reinstall, then Settings → Snowdoku Plus → Restore Purchases.
- [x] **Switch plans:** Manage Subscription → monthly to yearly.
- [x] **TestFlight build:** skipped (Dec 19, 2026, the user's call): the sandbox purchase already worked.

## Game Center setup (needs your Apple account)

The app code is done (`App/Shared/GameCenter.swift`) and reports everything, but nothing shows up in Game Center until it's configured on Apple's side. Everything to enter is in `Design/achievements/GameCenter.json`, with badge art in `Design/achievements/badges/`. Identifiers must match exactly.

- [x] **Xcode signing:** the team (`PK7HCG46US`) is in `project.yml`, and automatic signing provisions the Game Center entitlement for iOS (TestFlight build 6) and macOS (checked Nov 28, 2026).
- [x] **App Store Connect → Snowdoku → Game Center:** enabled (Nov 28, 2026), and turned on for the 1.0 App Store version. iOS and macOS share one app record, so no group is needed.
- [x] **60 achievements, 728 points** in App Store Connect with en-US text and badges, checked against `GameCenter.json`.
- [x] **2 leaderboards** (`snowdoku.daily`, recurring daily from Nov 29, 2026, 00:00 UTC; `snowdoku.streak`, classic), with text and badges.
- [x] **iOS/macOS 26 challenge:** `snowdoku.challenge.daily` on the daily leaderboard, with text and art.
- [x] **iOS/macOS 26 activities:** `snowdoku.activity.chapter` (property `chapter`, e.g. `fullHouse`) and `snowdoku.activity.daily`, with text and art.
- [x] **Sandbox test:** Done (Nov 29, 2026): it shows up in the Games app and works. Earlier note: TestFlight build 6 already has all of this and runs against the Game Center sandbox, so install it on a device (or run a signed **Release** build), and check that sign-in, achievements and the leaderboards work. Debug builds stay quiet and skip Game Center under the DEBUG launch arguments.
- [x] **Signed Mac build:** `xcodebuild ... -destination 'platform=macOS' -configuration Release -allowProvisioningUpdates build` (no `CODE_SIGN_ENTITLEMENTS=`) signs with the team and carries `com.apple.developer.game-center` (Nov 28, 2026). Still to do: run it and sign in, as part of the sandbox test.

## Ratings and detectors: what HoDoKu disagrees with

Found with `Engine/Tools/hodoku-compare.sh` (Nov 2026). Each change moves ratings, so it means re-rating the bank (changes dailies), re-checking drills and re-mining parts of the campaign: make the engine changes first, then re-rate and re-mine once.

Decided so far (Nov 27, 2026):
- **Avoid techniques of last resort in our puzzles** (Sudopedia's list: Forcing Net, Tabling, GEM, Bowman Bingo, Trial & Error, Nishio, Templating, Guessing). Today every Impossible puzzle needs a forcing chain or net (tabling), Kraken or Mutant Fish or a Death Blossom; no Master puzzle needs any of those (checked Nov 29, see below).
- **Separate solving order from difficulty**, as HoDoKu does: a move can be worth looking for early, but a puzzle that can be solved without a technique is easier than one that needs it.
- **Keep the Impossible tier** (forcing chains and nets), but nothing else should expect those techniques to be used (campaign, drills, hints for lower tiers). When the solver improves and an Impossible puzzle no longer needs a forcing step, it moves down a tier: re-rating hands those puzzles to the lower tiers.
- **Keep the score bump as is:** a long solve with easy techniques stays easier (don't adopt HoDoKu's lower caps).
- **Close HoDoKu's detector gaps** (doubly-linked ALS-XZ, extended Sue de Coq, larger ALSs) and **lengthen chains**.
- **Missing-candidate URs:** try them as a separate, harder technique and test how they play.
- **Find out why** HoDoKu never reports our finned/sashimi Jellyfish. (Done: complementary fish, see below.)

- [x] **Solve order is separate from score in HoDoKu.** Done: levels set difficulty, `HumanSolver.allStrategies` has its own order. It solves in a hand-curated order and uses base scores only for rating; our `Technique.score` does both, and copied HoDoKu's *score* order. E.g. HoDoKu tries Finned X-Wing after every wing and uniqueness technique (score 130 but late in the order); we try it before plain X-Wing, so it's chosen 3× as often. HoDoKu also tries quads and basic fish (to Jellyfish) before Skyscraper, Kite and the wings.
- [x] **HoDoKu leaves out Kraken Fish, Mutant fish, Franken Jellyfish and Death Blossom** by default (its solver goes from Franken Swordfish to forcing chains). Done Nov 29, 2026: all four are Impossible-only, so every puzzle below Impossible solves without them (`LevelTests.hodokuSkippedTechniquesAreImpossibleOnly` checks the bank). Kraken and Mutant Fish were already Impossible, and our Franken Fish stops at Swordfish size (no Franken Jellyfish), so only Death Blossom moved (Master 3 → Impossible; it now sits with Mutant and Kraken in the solve order). Before: 22 bank puzzles below Impossible used any of the four, all Master 3 with one Death Blossom each (Kraken, Mutant and Franken Jellyfish: 0 below Impossible). After re-rating: 2 still solve at Master 3 (Franken Fish or an ALS Chain instead), 20 need the Death Blossom and become Impossible (with no forcing step: the Death Blossom is their only Impossible move). Not a detector gap: HoDoKu's default solver (ALS Chains to 7 sets, no Death Blossom) needs a forcing chain for all 20 too. Master 3 was topped up with 20 fresh puzzles (back to 250); Impossible has 546. The 20 moves change some Master 3 dailies. Drills and campaign were unaffected (the campaign never used Death Blossom). The old note here was stale: no Master puzzle uses Kraken Fish any more, and the 50 Impossible puzzles whose hardest step is Kraken (no forcing step for us) all need a forcing chain in HoDoKu as well, so they belong in Impossible.
- [x] **Uniqueness with missing candidates** (HoDoKu default: on). A rectangle still counts when a corner's digit was already eliminated, since the swapped grid would still be a second solution. A separate technique, `uniqueRectangleMissing` (Hard 4, score 180, every UR type plus Hidden Rectangle; a missing digit must not be ruled out by a given, as in HoDoKu). In the bank since the level re-rate (300 puzzles use it, 141 as their hardest), with 20 drills, and in the campaign as the lead of the "Advanced Rectangles" chapter (part 4, after Swordfish, with UR Types 3 and 6). UR Type 3 also takes a single extra digit as the virtual cell and subsets of any size (HoDoKu does both); the 6 Type 3 positions HoDoKu still finds have a corner with neither rectangle digit, which makes them plain naked subsets. Hints draw the lost digit as a **ghost candidate** (`Highlight.Role.ghost`): a faint note in a dashed yellow outline in its corner, from the region level on, and the region and pattern texts say what the dashed note is. Decided overnight Nov 29, 2026 without the user, so worth a look: the chapter's placement and family (UR3 and UR6 are the other Hard 4 uniqueness techniques and weren't in any chapter), and the ghost's look.
- [x] **Doubly-linked ALS-XZ** (two restricted commons: both ALSs become locked sets). Done, as part of ALS-XZ; ALSs now have no size limit (HoDoKu's MISSED for ALS-XZ went from 7,105 to 0 of 36k Hard+ positions).
- [x] **Chain length:** chains have no length limit now (was 15 links), and grouped chains gained three link types they were missing (a group as a chain's start, a box's strong link between a row and a column segment, and a group-to-cell end with different digits). HoDoKu's chain-family MISSED counts go to ~0 (Discontinuous Nice Loop 17, Grouped AIC 1 over 36,550 Hard+ positions). The solver barely notices: it picks the shortest chain, so 4 Masters move to Expert, 5 Impossible puzzles stop needing a forcing step (to Master) and 2 Masters stop needing Kraken Fish. Long chains add 10 per link beyond 9 to the total score (`Step.score`), and a long enough chain counts as a Master move (`Step.difficulty`: X-Chain from 14 links, XY-Chain 12, Continuous Nice Loop 11; never Impossible). That moves 59 bank Experts to Master, so Expert needs a top-up after the re-rate. Kraken Fish's other causes are the ALS gaps below.
- [x] **Caps:** ALS-XY-Wing, Death Blossom and ALS Chain take ALSs of any size, and ALS Chains may overlap except between neighbors, as in HoDoKu. Done Nov 29, 2026: ALS Chains go to 7 sets, like HoDoKu (was 5), and the 400k-node DFS is gone. The search now works per start set in layers over (set, link digit) states, tracking which first-link digits reach each state, so it finds every removal of a chain of up to 7 distinct sets in polynomial time, then rebuilds an actual chain for it (`alsChainPathBudget` caps that rebuild; it isn't the limit in practice). Removals reachable only by a walk that reuses a set are skipped, as in HoDoKu. Shortest chains come first; find-all reports each removal once. HoDoKu MISSED over 62,100 Hard+ positions: ALS Chain 10,360 → 0, ALS-XY-Wing 92 → 25. It's faster too (`restrictedCommons` got bit loops as well): re-rating the bank ≈44 s vs ≈62 s, `swift test` 71 s vs ~100 s, hard positions with no chain 4 ms vs 48 ms. Re-rating moved 5 Impossible puzzles to Master 3 (their hardest was Death Blossom, Franken or Kraken Fish). Measure with `sudokugen als-bench`. cellForcingChain still has 16 drills (17 before; 8 minutes of mining found no more).
- [x] **Sue de Coq:** HoDoKu's extended forms (extra digits outside the intersection, a digit in both parts, the spare intersection cell in either part, up to 4 cells per part) are supported; MISSED went from 224 to 2.
- [x] **Tier scale:** Decided Nov 29, 2026: keep ours. tiers match HoDoKu's exactly through our Medium. HoDoKu caps Unfair at a total of 1,800, so it calls 82% of our Master and a third of our Expert "Extreme", by score alone (never because a forcing chain was needed). Probably keep ours (Impossible = forcing chains is a v1 decision), but note the disagreement.
- [x] **Patterns HoDoKu rejects:** our size-n fish included ones whose *complement* is smaller. With U lines missing the digit, the lines outside a fish's cover hold it only in the lines outside its base (plus the same fins), so they form a fish of size U - n with the same eliminations; HoDoKu reports only the smaller one. A "Jellyfish" on a digit with 6 unsolved lines is an X-Wing seen from the other side. `Fish` now leaves those to the smaller fish (or, at size 1, to a single or claiming), unless the complement has a line without candidates, where the big fish is the real one. No bank rating moved (the smaller fish always came first in the solve), and every fish's MISSED is 0.
- [x] **Campaign fish spotlights were degenerate:** re-merged from the archive and re-mined on the cluster (2 h): every Swordfish/Jellyfish family spotlight has 8 genuine puzzles again.

## Difficulty levels (decided Nov 28, 2026; built: `Level`, Free Play tier → level)

Easy to Medium added 19 techniques at once. Instead, each headline tier gets numbered levels, and each level adds **at most 3 techniques** to everything below it. Pure variants count as one: Finned = Sashimi, Locked = Naked, UR Type 5 = UR Type 2. Levels follow the order a player should learn techniques in. A puzzle's level is **the smallest technique set that solves it**, which goes with separating solve order from score (above). Build both together and re-rate everything once.

**Merged Jan 1, 2027** (the user's call; the table shows the result): triples moved from Easy 3 to the top of Medium, since they're hard to see without full notes, and the small levels below Expert were combined, so the three-technique limit is gone there. Notes below and elsewhere with numbered levels from before then use the old numbers.

| Level | New techniques |
|---|---|
| Beginner | Full House, Hidden Singles, Naked Single |
| Easy | Pair Singles, Pointing, Claiming, Naked/Locked Pair, Hidden Pair |
| Medium 1 | X-Wing, Finned/Sashimi X-Wing, Skyscraper, 2-String Kite, Turbot Fish |
| Medium 2 | UR Type 1, UR Type 2 (+5), BUG+1 |
| Medium 3 | UR Type 4, Naked/Locked Triple, Hidden Triple, Naked Quad, Hidden Quad |
| Hard 1 | XY-Wing, XYZ-Wing, Remote Pair, W-Wing, Empty Rectangle |
| Hard 2 | Swordfish, Jellyfish |
| Hard 3 | UR Type 3, UR Type 6, UR with a missing candidate |
| Expert 1 | Hidden Rectangle, Avoidable Rectangle 1 and 2 |
| Expert 2 | Simple Coloring Trap, Color Wrap, Multi-Coloring |
| Expert 3 | X-Chain, XY-Chain, WXYZ-Wing |
| Expert 4 | Finned/Sashimi Swordfish, Finned/Sashimi Jellyfish, Continuous Nice Loop |
| Master 1 | Discontinuous Nice Loop, AIC, Grouped AIC |
| Master 2 | ALS-XZ, ALS-XY-Wing, Sue de Coq |
| Master 3 | ALS Chain, Franken Fish (X-Wing and Swordfish size) |
| Impossible | Death Blossom, Mutant Fish, Kraken Fish (HoDoKu leaves all three out by default), forcing chains and nets, trial and error (no levels) |

Also decided:
- **Free Play:** pick the headline tier first, then the level within it.
- **Achievements and dailies stay per headline tier.** A daily of a tier draws from all its levels in equal proportions (changed Nov 28 from "the highest level"); Free Play also has "All <tier>". The 500-puzzle minimum is per headline tier; each level needs enough to play (~200), which means targeted mining for thin ones (Medium 4's quads, Expert 2's coloring, Expert 4, Master 3).
- [x] **Revisit: 500-puzzle minimum per headline tier, not per level.** Done Nov 29, 2026: every level now has 520 (10,968 puzzles, 2.7 MB, up from 6,381 and 1.6 MB). Plain `generate --level` reached every level within a minute, even Medium 4, Expert 2, Expert 4 and Master 3, so no targeted mining was needed. Lines were only appended, so dailies are unchanged (their pools stay pinned at the old sizes). Note: 234 of Expert 1's 520 are bumped Hard puzzles (long solves), so under half of Expert 1 needs an Expert 1 technique.
- Long chains (PR #8 makes very long chains Master) mean a level's chain techniques come with a length limit.
- Measure after re-rating; a level with too few puzzles that truly need its techniques may merge with a neighbor.

## Campaign puzzles

- [x] **Campaign vs. the new levels.** Decided Nov 29, 2026 (overnight, while you were away; easy to revisit): **add chapters and line parts up with tiers.** Every technique below Impossible now has a chapter (36 chapters; was 30, counting ur-missing's Advanced Rectangles), and part N teaches exactly tier N's techniques: part 3 Patterns = Medium, 4 Wings & Fish = Hard, 5 Chains = Expert, 6 Master = Master (`CampaignTests.partsCoverTheirTiers` keeps it that way). The path shows each part's tier in its header and each chapter's levels ("Medium 3–4") under its title.
  - New chapters: Quads (part 3), Hidden & Avoidable: Hidden Rectangle and Avoidable Rectangles 1 and 2 (part 5, first), Coloring (part 5), Nice Loops: Continuous Nice Loop, split out of the AIC chapter (part 5, last), Sue de Coq and Franken Fish (part 6, after ALS).
  - Changed: Unique Rectangles gained UR Type 5 and lost Hidden Rectangle; AIC lost Continuous Nice Loop; Remote Pair moved to part 4 (it's Hard 1 now). Order within a part is unchanged otherwise (Finned X-Wing, Medium 1, still comes after the Medium 2 single-digit patterns).
  - A chapter already reached stays open when a new one is inserted before it (`CampaignProgress.isUnlocked`); Continue goes to the first unfinished chapter, which for existing players is the first new one.
  - **Achievements:** nothing to change in App Store Connect. The seven parts keep their names, so the descriptions ("Finish every chapter in part 3, Patterns.") still hold; progress is a fraction of each part's chapters, so players who already finished a part keep its achievement and others see their bar drop a little.
  - **Puzzles:** every chapter's pools are full (8 per spotlight member and kind, 150 endless) except **Sue de Coq**: 8 spotlights but only 2 practice, 1 mixed (both Mixed steps play it), 3 boss and 6 endless puzzles. With everything through Master 2 allowed, ALS-XZ and the chains almost always do Sue de Coq's job, so puzzles that truly need it are rare: two hours on tc-01 (16 cores) plus tc-02 found 6 more. More mining helps a little; allowing fewer techniques in its practice puzzles (say, not the ALS family) would help a lot, but would bend the rule that practice may use everything taught so far. Open question for you.
  - Spotlights the miner can't reach from givens (UR Type 5, both Avoidable Rectangles, Sue de Coq, Franken Fish) come from `sudokugen campaign-cuts`: mid-solve starts cut from real solves of puzzles that use the technique (bank, drills, and `generate --technique` output).
  - UR Types 3 and 6 are taught with UR with a missing candidate in ur-missing's Advanced Rectangles (part 4, last). Death Blossom is Impossible now, so it has no chapter.
- [x] **Finned Swordfish endless:** 150 now (campaign-merge reuses practice and boss puzzles, re-checked).
- [x] Forcing Chains endless: 150 now.

## Overnight report: levels and campaign (Nov 29, 2026)

- **Bank:** 520 puzzles per level (10,968 in all, 2.7 MB), see "Revisit: 500-puzzle minimum" above. Lines only appended, so dailies are unchanged.
- **Campaign:** 36 chapters, parts line up with tiers; see "Campaign vs. the new levels" above. Mined on tc-00..tc-02 from 00:45 to 04:55 (new chapters first, then Sue de Coq and Quads), plus `campaign-cuts` and `generate --technique` on the laptop for spotlights the miner can't reach. Campaign.json re-merged from the whole archive; the archive gained ~10,000 lines (164,081).
- **Still open:** Sue de Coq's thin pools (above). Nothing is mining now; cluster jobs are cleaned up (`~/snowdoku/Seeds.tsv`, `focus2.sh` and `focus3.sh` stay on the VMs for reuse).

## In-game controls

- [ ] **Review the controls during a solve** (Dec 5, 2026). Make sure every feature a player needs is on screen in each pad layout, with and without Smart Entry, and add a couple more. Today one pad has Undo, Fill and Hint but no Erase. Two pads have a row of Undo, Erase, Fill and Hint. With Smart Entry on, the number pad picker's labels ("Two pads", "One pad with a Notes switch") don't match what the player sees. Decide then whether the picker stays or goes while Smart Entry is on.
