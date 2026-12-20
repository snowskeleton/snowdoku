#!/bin/bash
# start.sh: nugget's nightly TestFlight build. launchd runs a copy of this at
# 3:00 (net.snowskeleton.snowdoku-nightly, see install.sh). It starts
# .github/workflows/nightly.yml on dev, follows that run and the TestFlight
# upload it starts, and records how they ended:
#   ~/Library/Logs/snowdoku-nightly/nightly.log   everything, appended nightly
#   ~/Library/Logs/snowdoku-nightly/status        one line: <time> <result> <details>
# Results: started, skipped (no changes), uploaded (build went to TestFlight),
# failed (with the failing run's URL), error (couldn't start or follow it).
# --dry-run checks gh works from launchd without starting anything.
set -uo pipefail

REPO=snowskeleton/snowdoku
LOGDIR="$HOME/Library/Logs/snowdoku-nightly"
export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
mkdir -p "$LOGDIR"
exec >>"$LOGDIR/nightly.log" 2>&1

log() { echo "$(date '+%F %T') $*"; }
status() { echo "$(date '+%F %T') $*" > "$LOGDIR/status"; log "status: $*"; }

log "---- start (pid $$) ----"

if [[ "${1:-}" == --dry-run ]]; then
  if gh auth status && gh run list -R "$REPO" --workflow nightly.yml -L 1; then
    log "dry run ok"; exit 0
  fi
  log "dry run failed"; exit 1
fi

# Start the run; retry a few times in case the network isn't up yet.
since=$(date -u -v-1M +%Y-%m-%dT%H:%M:%SZ) # a minute early, for clock skew
for try in 1 2 3 4 5 6; do
  gh workflow run nightly.yml -R "$REPO" --ref dev && break
  [[ $try == 6 ]] && { status "error: couldn't start nightly.yml"; exit 1; }
  log "start failed (try $try), retrying in 5 min"; sleep 300
done

# Find the run it made (the newest workflow_dispatch run created since then).
run_after() { # workflow, ISO time -> id of the first run created at or after it
  gh run list -R "$REPO" --workflow "$1" -L 10 --json databaseId,createdAt \
    --jq "[.[] | select(.createdAt >= \"$2\")] | sort_by(.createdAt) | .[0].databaseId // empty"
}
id=""
for _ in $(seq 1 30); do
  id=$(run_after nightly.yml "$since"); [[ -n "$id" ]] && break; sleep 10
done
[[ -n "$id" ]] || { status "error: started nightly.yml but can't find its run"; exit 1; }
url="https://github.com/$REPO/actions/runs/$id"
status "started $url"

gh run watch "$id" -R "$REPO" --exit-status --interval 60 >/dev/null
conclusion=$(gh run view "$id" -R "$REPO" --json conclusion --jq .conclusion)
log "nightly $id: $conclusion"
if [[ "$conclusion" != success ]]; then
  status "failed nightly $url ($conclusion)"; exit 1
fi

# Skipped? Then the tests and tag jobs didn't run.
tag_job=$(gh run view "$id" -R "$REPO" --json jobs --jq '.jobs[] | select(.name=="Tag and upload") | .conclusion')
if [[ "$tag_job" != success ]]; then
  status "skipped: no changes on dev since the last build ($url)"; exit 0
fi

# The tag job started testflight.yml; follow that too.
tid=""
for _ in $(seq 1 30); do
  tid=$(run_after testflight.yml "$since"); [[ -n "$tid" ]] && break; sleep 10
done
[[ -n "$tid" ]] || { status "error: nightly tagged a build but no TestFlight run appeared ($url)"; exit 1; }
turl="https://github.com/$REPO/actions/runs/$tid"
build=$(gh run view "$tid" -R "$REPO" --json headBranch --jq .headBranch)
log "testflight $tid for $build: $turl"
gh run watch "$tid" -R "$REPO" --exit-status --interval 60 >/dev/null
tconclusion=$(gh run view "$tid" -R "$REPO" --json conclusion --jq .conclusion)
if [[ "$tconclusion" == success ]]; then
  status "uploaded $build $turl"
else
  status "failed testflight $build $turl ($tconclusion)"; exit 1
fi
