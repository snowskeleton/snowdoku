#!/usr/bin/env python3
"""Compares the ad groups (App/Shared/AdGroup.swift) from exported events.

  python3 Scripts/ad_groups.py events.ndjson [more.ndjson ...] [--channel app_store] [--today YYYY-MM-DD]

The files are NDJSON from the metrics server's exportEvents (see Docs/ad-groups.md for which events).
Ranges are 95% (Wilson): groups whose ranges overlap a lot can't be told apart yet.
"""
import argparse
import datetime as dt
import json
from collections import Counter, defaultdict
from math import sqrt

GROUPS = ["standard", "few", "lots", "tons"]
DAYS = [1, 7, 30]


def wilson(k, n, z=1.96):
    if n == 0:
        return 0.0, 1.0
    p = min(k / n, 1)
    mid = p + z * z / (2 * n)
    half = z * sqrt(p * (1 - p) / n + z * z / (4 * n * n))
    return max(0, (mid - half) / (1 + z * z / n)), min(1, (mid + half) / (1 + z * z / n))


def share(k, n):
    if n == 0:
        return "-"
    lo, hi = wilson(k, n)
    return f"{k}/{n} {k / n:.0%} ({lo:.0%}-{hi:.0%})"


def rows(events, channel, today):
    installs, back = defaultdict(Counter), {g: Counter() for g in GROUPS}
    count, seconds, active = {g: Counter() for g in GROUPS}, Counter(), Counter()
    for e in events:
        s, n = e.get("stringProps") or {}, e.get("numericProps") or {}
        g = s.get("ad_group")
        if g not in GROUPS or s.get("channel") != channel or "ad_day" not in n:
            continue
        day = int(n["ad_day"])
        first = dt.datetime.fromtimestamp(e["ts"] / 1000, dt.timezone.utc).date() - dt.timedelta(days=day)
        name = e["name"]
        count[g][name] += 1
        if name == "app_backgrounded":
            seconds[g] += n.get("seconds", 0)
        if name == "active_day":
            active[g] += 1
            if day == 0:
                installs[g][first] += 1
            # Only installs old enough to have reached the day, with a day to spare for time zones and late sends.
            if day in DAYS and first <= today - dt.timedelta(days=day + 1):
                back[g][day] += 1
    out = []
    for g in GROUPS:
        total, a = sum(installs[g].values()), active[g]
        row = {"group": g, "installs": total}
        for d in DAYS:
            old = sum(c for f, c in installs[g].items() if f <= today - dt.timedelta(days=d + 1))
            row[f"back on day {d}"] = share(back[g][d], old)
        row["days used per install"] = f"{a / total:.1f}" if total else "-"
        row["finished per day used"] = f"{count[g]['game_completed'] / a:.1f}" if a else "-"
        row["minutes per day used"] = f"{seconds[g] / 60 / a:.0f}" if a else "-"
        row["ads per day used"] = f"{count[g]['ad_shown'] / a:.1f}" if a else "-"
        row["opened Plus"] = str(count[g]["plus_opened"])
        row["subscribed"] = share(count[g]["plus_subscribed"], total)
        row["turned analytics off"] = share(count[g]["analytics_disabled"], total)
        out.append(row)
    return out


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("files", nargs="+")
    p.add_argument("--channel", default="app_store")
    p.add_argument("--today", type=dt.date.fromisoformat, default=dt.datetime.now(dt.timezone.utc).date())
    a = p.parse_args()
    # By ID, so files that overlap count once.
    events = {}
    for f in a.files:
        with open(f) as lines:
            for line in lines:
                if line.strip():
                    e = json.loads(line)
                    events[e["id"]] = e
    table = rows(events.values(), a.channel, a.today)
    for key in table[0]:
        print(f"{key:24}" + "".join(f"{str(r[key]):26}" for r in table))


if __name__ == "__main__":
    main()
