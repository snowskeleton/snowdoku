# Reminders

The question: do notifications bring players back, and what do they do once they're here?

Reminders are local notifications, planned on the device (`App/Reminders/`). There's no server and no push token. They're off until the player says yes to one offer, shown once, on leaving their second finished puzzle, or turns them on in Settings → Reminders. The system's own prompt comes only after a yes, since it can be asked only once.

Each visit plans the next three: the next day, day 3 and day 7 after it, at 6 PM or the player's own time. Coming back starts the plan over, so a player gets at most one a day, and one who stays away gets three and then silence. A daily already solved gets no reminder. With a streak of two days or more that the day's puzzle would extend, the text mentions it (`kind` is `streak`, otherwise `daily`). A tap opens the day's puzzle, or Home if it's solved.

## Why some are held back

Players who get reminders and come back might have come back anyway. So each planned reminder has a 1 in 4 chance of being held back: nothing is sent, but it's tracked just the same (`arm` is `held` rather than `sent`). The difference in how many come back within a day is what reminders do. Taps alone can't say that. They also miss people who saw the reminder and opened the app from its icon.

It's drawn per reminder rather than per player, because installs are few and each player gives many reminders. Nothing is held back for a player with Share Usage Data off. To end the experiment, set `ReminderPlan.holdout` to 0.

## What's measured

| Event | When | Properties |
|---|---|---|
| `reminder_offer_shown`, `reminder_offer_answered` | The offer | `answer`: `yes`, `no`, `dismissed` |
| `reminder_permission` | The system's prompt was answered | `granted`, `from` (`offer`, `settings`) |
| `reminders_on`, `reminders_off` | Switched | `from` (`offer`, `settings`, `system`) |
| `reminder_planned` | A reminder was planned | `arm`, `step` (1 to 3), `day`, `hour`, `kind` |
| `reminder_cancelled` | The player came by before it was due, or turned them off | the same |
| `reminder_due` | The first visit after it was due | the same, with `minutes` from when it was due to the visit, and `allowed` (the system still let us send) |
| `reminder_opened` | It was tapped | the same, with `minutes` |

Every event from a tap until the player leaves the app also carries `from_reminder` (the kind), so `app_backgrounded` gives the length of the visit, and `game_started`, `game_completed` and the rest say what they did. Coming back later is a new visit, without it. The daily `settings` event has `reminders`, on or off.

An app can't run when its notification arrives, so nothing is sent at that moment. A player who never returns leaves a `reminder_planned` with no `reminder_due` or `reminder_cancelled` after it, and counts as not back.

## Reading it

Export all events for the app from the day reminders shipped (metrics MCP, `exportEvents`, `ndjson`, paging by `after`). Then:

```bash
python3 Scripts/reminders.py *.ndjson
```

It leaves out TestFlight unless asked (`--channel testflight`), and reminders due in the last two days. The ranges treat every reminder as independent. Several come from the same player, so the true ranges are wider: don't call it on a narrow gap. To tell 40% back from 30% takes about 280 held and 840 sent.

## Trying it

Debug builds have "Send in 5 seconds" in Settings → Reminders. `-reminderOffer` (with `-home`) shows the offer. Debug builds hold nothing back unless they send metrics (`-sendMetrics`).
