#!/usr/bin/env python3
"""Runs the UI tests split across this Mac and salty, by test method, on several simulators each.

    Scripts/uitests.py                     # every UI test
    Scripts/uitests.py SettingsTests DrillTests/testSomething   # just these
    Scripts/uitests.py --local-only        # without salty
    Scripts/uitests.py --no-build          # reuse the last builds

How it works: the working tree (uncommitted changes included) is copied to salty with rsync, and
both machines run `build-for-testing` at the same time (salty has its own Xcode, so it builds its
own products). Then every test method is dealt out to shards, longest first, by its last run time
(`.build/uitest-times.json`, updated after each run; unknown tests count 20 s). Each shard is one
`xcodebuild test-without-building` on its own simulator ("Snowdoku UITest <n>", made on first use),
so a slow class is spread across shards instead of holding up one worker. Prints the failures and
the slowest shard; exits non-zero when anything failed.
"""
import argparse
import concurrent.futures as cf
import json
import os
import pathlib
import re
import shlex
import subprocess
import sys
import time

ROOT = pathlib.Path(__file__).resolve().parent.parent
TIMES = ROOT / ".build" / "uitest-times.json"
REMOTE = "salty"
REMOTE_DIR = "bin/snowdoku/uitest"          # under salty's home: src/ and .build/
DEVICE_TYPE = "iPhone 18 Pro"
SIM_PREFIX = "Snowdoku UITest"
SKIPPED_CLASSES = {"ScreenshotSetupTests"}  # skips itself; not worth a launch
SALTY_SLOWER = 1.7   # a test there takes this much longer than here (6 simulators at once); times are stored as here
RESULT = re.compile(r"Test [Cc]ase '(?:-\[\w+\.)?(\w+)[./ ](\w+?)(?:\(\))?\]?' (passed|failed|skipped) (?:on .*?)?\(([\d.]+) seconds\)")


def sh(cmd, remote=False, check=True, capture=True):
    if remote:
        cmd = ["ssh", REMOTE, " ".join(shlex.quote(c) for c in cmd)] if isinstance(cmd, list) else ["ssh", REMOTE, cmd]
    r = subprocess.run(cmd, cwd=ROOT, text=True, capture_output=capture)
    if check and r.returncode != 0:
        sys.exit(f"failed: {' '.join(map(str, cmd))[:200]}\n{(r.stdout or '')[-3000:]}{(r.stderr or '')[-3000:]}")
    return r


def all_tests():
    tests = []
    for f in sorted((ROOT / "UITests").glob("*.swift")):
        text = f.read_text()
        for cls, body in re.findall(r"class (\w+)\s*:\s*XCTestCase\s*\{(.*?)(?=\nfinal class |\nclass |\Z)", text, re.S):
            if cls in SKIPPED_CLASSES:
                continue
            tests += [f"{cls}/{m}" for m in re.findall(r"func (test\w+)\s*\(", body)]
    return tests


def pick(tests, wanted):
    if not wanted:
        return tests
    return [t for t in tests if any(t == w or t.startswith(w + "/") for w in wanted)]


def build_cmd(derived):
    return ["xcodebuild", "build-for-testing", "-project", "Snowdoku.xcodeproj", "-scheme", "Snowdoku",
            "-destination", f"platform=iOS Simulator,name={DEVICE_TYPE}", "-derivedDataPath", derived, "-quiet"]


def build_local():
    t = time.time()
    r = sh(build_cmd(".build/xcode"), check=False)
    if r.returncode != 0:
        sys.exit("local build failed:\n" + "\n".join(l for l in (r.stdout + r.stderr).splitlines() if "error:" in l)[-3000:])
    return time.time() - t


def build_remote():
    t = time.time()
    sh(["ssh", REMOTE, f"mkdir -p {REMOTE_DIR}/src"])
    sh(["rsync", "-a", "--delete", "--exclude", ".build/", "--exclude", ".git/", "--exclude", "xcuserdata/",
        "--exclude", ".DS_Store", f"{ROOT}/", f"{REMOTE}:{REMOTE_DIR}/src/"])
    cmd = f"cd {REMOTE_DIR}/src && " + " ".join(shlex.quote(c) for c in build_cmd("../.build/xcode"))
    r = sh(cmd, remote=True, check=False)
    if r.returncode != 0:
        sys.exit("salty build failed:\n" + "\n".join(l for l in (r.stdout + r.stderr).splitlines() if "error:" in l)[-3000:])
    return time.time() - t


def simulators(n, remote):
    """UDIDs of n test simulators, made and booted as needed."""
    listing = json.loads(sh(["xcrun", "simctl", "list", "devices", "available", "-j"], remote=remote).stdout)
    have = {d["name"]: (d["udid"], d["state"]) for rt in listing["devices"].values() for d in rt}
    udids = []
    for i in range(1, n + 1):
        name = f"{SIM_PREFIX} {i}"
        if name in have:
            udid, state = have[name]
        else:
            udid, state = sh(["xcrun", "simctl", "create", name, DEVICE_TYPE], remote=remote).stdout.strip(), "Shutdown"
        if state != "Booted":
            sh(["xcrun", "simctl", "boot", udid], remote=remote, check=False)
        udids.append(udid)
    return udids


def xctestrun(remote):
    base = f"{REMOTE_DIR}/.build/xcode/Build/Products" if remote else str(ROOT / ".build/xcode/Build/Products")
    out = sh(f"ls -t {base}/*.xctestrun | head -1", remote=remote).stdout.strip() if remote else \
        sh(["sh", "-c", f"ls -t {base}/*.xctestrun | head -1"]).stdout.strip()
    return out


def run_shard(shard, remote, udid, testrun, index):
    args = ["xcodebuild", "test-without-building", "-xctestrun", testrun, "-destination", f"id={udid}"]
    args += [f"-only-testing:SnowdokuUITests/{t}" for t in shard]
    t = time.time()
    r = sh(args, remote=remote, check=False)
    out = r.stdout + r.stderr
    results = {f"{c}/{m}": (s, float(d)) for c, m, s, d in RESULT.findall(out)}
    log = ROOT / ".build" / f"uitest-shard-{'salty' if remote else 'local'}-{index}.log"
    log.write_text(out)
    missing = [x for x in shard if x not in results]
    return results, missing, time.time() - t, log


def deal(tests, times, speeds):
    """Longest first, each to the shard that would finish it soonest. A bin is [seconds, tests, slowdown]."""
    bins = [[0.0, [], f] for f in speeds]
    for t in sorted(tests, key=lambda t: -times.get(t, 20)):
        b = min(bins, key=lambda b: b[0] + times.get(t, 20) * b[2])
        b[0] += times.get(t, 20) * b[2]
        b[1].append(t)
    return bins


def main():
    p = argparse.ArgumentParser()
    p.add_argument("tests", nargs="*", help="classes or Class/testMethod; all by default")
    p.add_argument("--local", type=int, default=5, help="simulators on this Mac")
    p.add_argument("--remote", type=int, default=6, help="simulators on salty")
    p.add_argument("--local-only", action="store_true")
    p.add_argument("--no-build", action="store_true")
    a = p.parse_args()
    if a.local_only:
        a.remote = 0

    tests = pick(all_tests(), a.tests)
    if not tests:
        sys.exit("no tests match")
    times = json.loads(TIMES.read_text()) if TIMES.exists() else {}
    a.local = min(a.local, len(tests))
    a.remote = min(a.remote, max(0, len(tests) - a.local))

    start = time.time()
    with cf.ThreadPoolExecutor() as pool:
        jobs = {}
        if not a.no_build:
            jobs["build here"] = pool.submit(build_local)
            if a.remote:
                jobs["build on salty"] = pool.submit(build_remote)
        sims_local = pool.submit(simulators, a.local, False)
        sims_remote = pool.submit(simulators, a.remote, True) if a.remote else None
        for name, j in jobs.items():
            print(f"{name}: {j.result():.0f} s", flush=True)
        udids = [(u, False) for u in sims_local.result()] + ([(u, True) for u in sims_remote.result()] if sims_remote else [])

    runs = {False: xctestrun(False), True: xctestrun(True) if a.remote else None}
    bins = deal(tests, times, [SALTY_SLOWER if remote else 1.0 for _, remote in udids])
    print(f"{len(tests)} tests on {a.local} simulators here and {a.remote} on salty, "
          f"~{max(b[0] for b in bins):.0f} s each", flush=True)

    failed, missing, slowest = [], [], (0, None)
    with cf.ThreadPoolExecutor(len(udids)) as pool:
        futures = [pool.submit(run_shard, b[1], remote, udid, runs[remote], i)
                   for i, (b, (udid, remote)) in enumerate(zip(bins, udids)) if b[1]]
        slow = {id(f): b[2] for f, b in zip(futures, (b for b in bins if b[1]))}
        for f in cf.as_completed(futures):
            results, miss, secs, log = f.result()
            bad = sum(1 for st, _ in results.values() if st == "failed") + len(miss)
            print(f"  {log.stem.removeprefix('uitest-shard-')}: {len(results)} run, {bad} failed, {secs:.0f} s"
                  f"  [{time.time() - start:.0f} s]", flush=True)
            for t, (status, d) in results.items():
                times[t] = round(d / slow[id(f)], 1)
                if status == "failed":
                    failed.append((t, log))
            missing += [(t, log) for t in miss]
            slowest = max(slowest, (secs, log.name))

    TIMES.parent.mkdir(exist_ok=True)
    TIMES.write_text(json.dumps(times, indent=0, sort_keys=True))
    print(f"done in {time.time() - start:.0f} s (slowest shard {slowest[0]:.0f} s, {slowest[1]})")
    for t, log in failed:
        print(f"FAILED {t}  ({log})")
    for t, log in missing:
        print(f"NO RESULT {t}  ({log})")
    if failed or missing:
        sys.exit(1)
    print(f"all {len(tests)} passed")


if __name__ == "__main__":
    main()
