# Ad groups

The question: how many ads will players put up with? On iPhone and iPad, each new install is drawn once, at random, into one of two equal groups (`App/Shared/AdGroup.swift`) and keeps it.

| Group | Ads |
|---|---|
| `standard` | A banner under every puzzle, as before |
| `more` | Also a banner on Home, Techniques and Statistics, and a full-screen ad when moving on from a completed puzzle, at most every 2 minutes |

Drills, lesson questions and puzzles left unfinished never bring up a full-screen ad. Snowdoku Plus and gift links remove every ad, whatever the group. The Mac has no ads and no groups.

Two groups rather than more, because installs are few (about one a day in December 2026) and puzzles are long (18 minutes at the median), so finer steps would look the same. The banners outside puzzles have their own AdMob unit, so what they earn shows apart. The two extras come as a package: a difference in retention can't be pinned on one of them.

Installs from before the experiment are `grandfathered`: the same ads as `standard`, kept apart because they weren't drawn (people who already stayed look more patient than new ones). Never compare them with the others. Deleting and reinstalling the app counts as a new install.

**It opens with the first release that has these groups.** To close it to new installs, empty `AD_INTERSTITIAL_UNIT_ID` in `project.yml`: later installs are then grandfathered, and those already drawn keep their group but get no full-screen ads.

## What's measured

Every event on iOS carries `ad_group`, `ad_day` (calendar days since the install was drawn, absent for grandfathered) and `channel`. There's still no user ID. Instead `active_day` goes out once per calendar day the app is used, so counting events counts installs: `active_day` with `ad_day` 7 over `active_day` with `ad_day` 0 is the share still playing after a week. Also: `ad_shown` (`placement`), `plus_opened`, `plus_subscribed` (`plan`). RevenueCat gets the group as the customer attribute `ad_group`, to compare ad income and subscriptions.

Players who turn off Share Usage Data disappear from the numbers, which looks like leaving. Compare "turned analytics off" between groups before trusting a difference in retention.

## Reading it

Export these events for the app (metrics MCP, `exportEvents`, `ndjson`, paging by `after`, from the day the experiment opened): `active_day`, `game_completed`, `app_backgrounded`, `ad_shown`, `plus_opened`, `plus_subscribed`, `analytics_disabled`. Then:

```bash
python3 Scripts/ad_groups.py *.ndjson
```

It leaves out TestFlight unless asked (`--channel testflight`), and counts only installs old enough to have reached each day.

Decide the measure before looking: day 7 retention first, then income per install. To tell 20% from 15% on day 7 takes about 900 installs in each group; to tell 20% from 10%, about 200. Don't stop early because a group is ahead.

## Trying a group

Debug builds have an Ad group picker in Settings, under Ads. `-adGroup <group>` as a launch argument does the same, and `-adPlaceholders` draws gray boxes for banners where ads don't load.
