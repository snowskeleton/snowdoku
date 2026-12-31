#!/usr/bin/env python3
"""What reminders do (App/Reminders, Docs/reminders.md), from exported events.

  python3 Scripts/reminders.py events.ndjson [more.ndjson ...] [--channel app_store] [--today YYYY-MM-DD]

The files are NDJSON from the metrics server's exportEvents. Ranges are 95% (Wilson).
"""
import argparse
import datetime as dt
import json
from collections import Counter
from statistics import median

from ad_groups import share

ARMS = ["sent", "held"]


def report(events, channel, today):
    last = (today - dt.timedelta(days=2)).isoformat()
    offers, permission, switched = Counter(), Counter(), Counter()
    slots, tapped, visits, did = Counter(), 0, [], Counter()
    for e in events:
        s, n, name = e.get("stringProps") or {}, e.get("numericProps") or {}, e["name"]
        if s.get("channel") != channel:
            continue
        if name == "reminder_offer_shown":
            offers["shown"] += 1
        elif name == "reminder_offer_answered":
            offers[s["answer"]] += 1
        elif name == "reminder_permission":
            permission[s["from"], s["granted"]] += 1
        elif name in ("reminders_on", "reminders_off"):
            switched[name, s["from"]] += 1
        elif name in ("reminder_planned", "reminder_cancelled", "reminder_due") and s["day"] <= last:
            slot = s["arm"], int(n["step"])
            slots[(name, *slot)] += 1
            if name == "reminder_due" and n["minutes"] <= 24 * 60:
                slots[("back", *slot)] += 1
        elif name == "reminder_opened" and s["day"] <= last:
            tapped += 1
        if "from_reminder" in s:
            did[name] += 1
            if name == "app_backgrounded":
                visits.append(n["seconds"] / 60)

    def line(label, value):
        print(f"{label:28}{value}")

    line("Offer shown", offers["shown"])
    line("  said yes", share(offers["yes"], offers["shown"]))
    granted = permission["offer", "yes"]
    line("  and allowed by the system", share(granted, offers["shown"]))
    line("Allowed from Settings", permission["settings", "yes"])
    line("Turned off", f"{switched['reminders_off', 'settings']} in the app, {switched['reminders_off', 'system']} in the system")
    print()

    def due(arm, steps):
        return sum(slots["reminder_planned", arm, i] - slots["reminder_cancelled", arm, i] for i in steps)

    print(f"{'Back within a day':28}{'sent':26}held back")
    for label, steps in [("1st reminder", [1]), ("2nd (day 3)", [2]), ("3rd (day 7)", [3]), ("all", [1, 2, 3])]:
        print(f"  {label:26}" + "".join(f"{share(sum(slots['back', a, i] for i in steps), due(a, steps)):26}" for a in ARMS))
    print()
    line("Tapped", share(tapped, due("sent", [1, 2, 3])))
    line("Visits from a tap", len(visits))
    if visits:
        line("  median minutes", f"{median(visits):.0f}")
    line("  puzzles started", did["game_started"])
    line("  puzzles completed", did["game_completed"])


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("files", nargs="+")
    p.add_argument("--channel", default="app_store")
    p.add_argument("--today", type=dt.date.fromisoformat, default=dt.date.today())
    a = p.parse_args()
    # By ID, so files that overlap count once.
    events = {}
    for f in a.files:
        with open(f) as lines:
            for l in lines:
                if l.strip():
                    e = json.loads(l)
                    events[e["id"]] = e
    report(events.values(), a.channel, a.today)


if __name__ == "__main__":
    main()
