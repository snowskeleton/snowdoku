#!/usr/bin/env python3
"""dashboard.py: write ~/Library/Logs/snowdoku-nightly/index.html, a page about
nugget's nightly builds: the current status, each run (with its log), and the
builds uploaded so far (build-* tags). launchd runs a copy every minute
(net.snowskeleton.snowdoku-dashboard, see install.sh); the page reloads itself,
so leaving it open in Safari keeps it current. Reads only local files and the
nightly clone's tags. Python 3.9, standard library only."""
import html, os, re, subprocess, time
from pathlib import Path

HOME = Path.home()
LOGS = HOME / "Library/Logs/snowdoku-nightly"
REPO = HOME / ".snowdoku-nightly/repo"
LOCK = HOME / ".snowdoku-nightly/lock"
OUT = LOGS / "index.html"
REPO_URL = "https://github.com/snowskeleton/snowdoku"

def read(p):
    try: return p.read_text(errors="replace")
    except OSError: return ""

def esc(s): return html.escape(s, quote=True)

def kind(text):
    for k in ("uploaded", "skipped", "failed", "error", "started"):
        if text.startswith(k): return k
    return "other"

LABEL = {"uploaded": "Uploaded", "skipped": "No changes", "failed": "Failed",
         "error": "Error", "started": "Running", "other": "—"}

# --- Runs, from nightly.log ---------------------------------------------------
log = read(LOGS / "nightly.log")
runs = []  # each: start, lines, statuses [(time, text)]
for chunk in re.split(r"(?m)^(?===== \d{4}-\d\d-\d\d \d\d:\d\d:\d\d nightly)", log):
    m = re.match(r"==== (\S+ \S+) nightly", chunk)
    if not m: continue
    statuses = re.findall(r"(?m)^(\d{4}-\d\d-\d\d \d\d:\d\d:\d\d) status: (.*)$", chunk)
    if not statuses and "dry run" in chunk: continue  # dry runs aren't builds
    runs.append({"start": m.group(1), "lines": chunk.rstrip().splitlines(), "statuses": statuses})
runs.reverse()

def lock_held():
    """The lock's owner is alive: one left by a power cut isn't a run (launch.sh clears it)."""
    pid = read(LOCK / "pid").strip()
    if not pid: return False
    r = subprocess.run(["ps", "-o", "command=", "-p", pid], capture_output=True, text=True)
    return "launch.sh" in r.stdout

running = lock_held()
status_line = read(LOGS / "status").strip()
st_time, st_text = "", ""
if status_line.count(" ") >= 2:
    d, t, st_text = status_line.split(" ", 2)
    st_time = f"{d} {t}"
st_kind = kind(st_text) if st_text else "other"
if st_kind == "started" and not running:
    st_kind, st_text = "error", st_text + " (but no run is going: it stopped without a result)"

def step_of(lines):
    steps = [l[3:] for l in lines if l.startswith("== ")]
    return steps[-1] if steps else "starting"

def duration(a, b):
    try:
        t = lambda s: time.mktime(time.strptime(s, "%Y-%m-%d %H:%M:%S"))
        s = int(t(b) - t(a)); return f"{s // 60} min {s % 60:02d} s" if s >= 60 else f"{s} s"
    except ValueError: return ""

def linkify(text):
    text = esc(text)
    text = re.sub(r"(https://[^\s)&]+)", r'<a href="\1">\1</a>', text)
    return re.sub(r"\b(build-\d+)\b", lambda m: f'<a href="{REPO_URL}/releases/tag/{m.group(1)}">{m.group(1)}</a>', text)

# --- Builds, from the clone's tags --------------------------------------------
builds = []
try:
    out = subprocess.run(["git", "-C", str(REPO), "tag", "-l", "build-*", "--sort=-v:refname",
                          "--format=%(refname:short)%00%(creatordate:format:%Y-%m-%d %H:%M)%00%(contents:subject)%00%(contents:body)%00%(*objectname:short)%(objectname:short)%01"],
                         capture_output=True, text=True, timeout=20).stdout
    for rec in out.split("\x01"):
        f = rec.strip("\n").split("\x00")
        if len(f) >= 5: builds.append(f)
except Exception: pass

# --- Page ---------------------------------------------------------------------
now = time.strftime("%Y-%m-%d %H:%M:%S")
cur = runs[0] if runs else None
headline = LABEL[st_kind]
if st_kind == "started" and cur:
    detail = f"Now: {esc(step_of(cur['lines']))} · since {esc(cur['start'][11:16])}"
else:
    detail = linkify(st_text) if st_text else "No runs yet."

rows = []
for i, r in enumerate(runs[:40]):
    final = [s for s in r["statuses"] if not s[1].startswith("started")]
    if final: k, text, end = kind(final[-1][1]), final[-1][1], final[-1][0]
    elif i == 0 and running: k, text, end = "started", f"{step_of(r['lines'])}…", now
    else: k, text, end = "error", "stopped without a result", ""
    commit = next((s[1][8:] for s in r["statuses"] if s[1].startswith("started ")), "")
    tail = "\n".join(l for l in r["lines"] if "IDETestOperationsObserverDebug" not in l)[-12000:]
    rows.append(f"""<tr class="{k}"><td>{esc(r['start'])}</td><td><span class="pill {k}">{LABEL[k]}</span></td>
<td>{linkify(text)}<div class="sub">{esc(commit)}</div></td><td>{duration(r['start'], end) if end else ''}</td></tr>
<tr class="logrow"><td colspan="4"><details{' open' if i == 0 and k in ('started', 'failed', 'error') else ''}><summary>Log</summary><pre>{esc(tail)}</pre></details></td></tr>""")

brows = []
for name, date, subject, body, sha in builds[:15]:
    notes = esc(body.strip()) or "(no notes)"
    brows.append(f"""<tr><td><a href="{REPO_URL}/releases/tag/{esc(name)}">{esc(name)}</a></td><td>{esc(date)}</td>
<td>{esc(subject)}<details><summary>Notes</summary><pre>{notes}</pre></details></td>
<td><a href="{REPO_URL}/commit/{esc(sha)}"><code>{esc(sha[:7])}</code></a></td></tr>""")

page = f"""<!DOCTYPE html>
<html lang="en"><head><meta charset="utf-8">
<meta http-equiv="refresh" content="{20 if running else 60}">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Snowdoku builds{' · running' if running else ''}</title>
<style>
:root {{ color-scheme: light dark; --bg:#f6f7f9; --card:#fff; --fg:#1d1f23; --mute:#6b7280; --line:#e3e5e9;
  --ok:#1a7f37; --bad:#cf222e; --run:#0969da; --skip:#6b7280; }}
@media (prefers-color-scheme: dark) {{ :root {{ --bg:#16181c; --card:#1f2228; --fg:#e8eaed; --mute:#9aa0a6; --line:#33373e;
  --ok:#3fb950; --bad:#f85149; --run:#58a6ff; --skip:#9aa0a6; }} }}
body {{ font: 14px/1.45 -apple-system, system-ui, sans-serif; background:var(--bg); color:var(--fg); margin:0; padding:24px; }}
main {{ max-width: 1000px; margin: 0 auto; }}
h1 {{ font-size: 20px; margin: 0 0 16px; }} h2 {{ font-size: 15px; margin: 28px 0 8px; }}
.card {{ background:var(--card); border:1px solid var(--line); border-radius:12px; padding:16px 18px; }}
.now {{ display:flex; gap:14px; align-items:center; }}
.big {{ font-size: 22px; font-weight: 650; }}
.dot {{ width:14px; height:14px; border-radius:50%; flex:none; }}
.dot.uploaded {{ background:var(--ok); }} .dot.failed, .dot.error {{ background:var(--bad); }}
.dot.skipped, .dot.other {{ background:var(--skip); }}
.dot.started {{ background:var(--run); animation: pulse 1.2s ease-in-out infinite; }}
@keyframes pulse {{ 50% {{ opacity:.3; }} }}
.mute, .sub {{ color:var(--mute); }} .sub {{ font-size:12px; }}
table {{ width:100%; border-collapse:collapse; }}
td {{ padding:8px 6px; border-top:1px solid var(--line); vertical-align:top; }}
tr.logrow td {{ border-top:none; padding-top:0; }}
.pill {{ display:inline-block; padding:1px 8px; border-radius:10px; font-size:12px; font-weight:600; color:#fff; white-space:nowrap; }}
.pill.uploaded {{ background:var(--ok); }} .pill.failed, .pill.error {{ background:var(--bad); }}
.pill.skipped, .pill.other {{ background:var(--skip); }} .pill.started {{ background:var(--run); }}
summary {{ cursor:pointer; color:var(--mute); font-size:12px; }}
pre {{ max-height: 420px; overflow:auto; font-size:11.5px; background:var(--bg); padding:10px; border-radius:8px; white-space:pre-wrap; }}
a {{ color:var(--run); }} td:first-child, td:nth-child(4) {{ white-space:nowrap; }}
</style></head><body><main>
<h1>Snowdoku nightly builds <span class="mute" style="font-weight:400;font-size:13px">on nugget · every night at 3:00</span></h1>
<div class="card now"><div class="dot {st_kind}"></div><div>
<div class="big">{headline}</div><div>{detail}</div>
<div class="sub">{esc(st_time)}{' · ' if st_time else ''}page updated {now[11:16]}</div></div></div>

<h2>Runs</h2>
<div class="card"><table>{''.join(rows) or '<tr><td class="mute">No runs yet.</td></tr>'}</table></div>

<h2>Builds</h2>
<div class="card"><table>{''.join(brows) or '<tr><td class="mute">No build tags found.</td></tr>'}</table></div>
<p class="sub">Files: {esc(str(LOGS))} (status, nightly.log) · <a href="{REPO_URL}/commits/dev">dev on GitHub</a></p>
</main></body></html>
"""
tmp = OUT.with_suffix(".tmp")
tmp.write_text(page)
os.replace(tmp, OUT)
