#!/bin/bash
# launch.sh: what launchd runs at 3:00 (net.snowskeleton.snowdoku-nightly).
# install.sh copies it to ~/.snowdoku-nightly/. It updates the clone in
# ~/.snowdoku-nightly/repo to origin/dev and runs that commit's
# Scripts/nightly/nightly.sh, so script changes on dev apply the next night.
# Logs to ~/Library/Logs/snowdoku-nightly/nightly.log.
#   launch.sh --dry-run   check fetch, push auth, gh and the key file; build nothing
set -uo pipefail

export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
home="$HOME/.snowdoku-nightly"
repo="$home/repo"
logs="$HOME/Library/Logs/snowdoku-nightly"
mkdir -p "$logs"
exec >>"$logs/nightly.log" 2>&1
status() { echo "$(date '+%F %T') $*" > "$logs/status"; echo "$(date '+%F %T') status: $*"; }

echo; echo "==== $(date '+%F %T') nightly (pid $$) ===="
# The lock names its owner. One whose owner is gone (the Mac lost power mid-build) is cleared.
owner="$(cat "$home/lock/pid" 2>/dev/null)"
if [[ -d "$home/lock" ]] && ! { [[ -n "$owner" ]] && ps -o command= -p "$owner" | grep -q launch.sh; }; then
  echo "clearing a lock left behind (pid ${owner:-unknown})"; rm -rf "$home/lock"
fi
if ! mkdir "$home/lock" 2>/dev/null; then
  echo "another nightly is running ($home/lock); not starting"; exit 0
fi
echo $$ > "$home/lock/pid"
trap 'rm -rf "$home/lock"' EXIT

# The network can lag after a wake; retry for half an hour.
for try in 1 2 3 4 5 6 7; do
  if [[ -d "$repo/.git" ]]; then
    git -C "$repo" fetch --quiet --force --prune --tags origin && break
  else
    git clone --quiet --filter=blob:none https://github.com/snowskeleton/snowdoku.git "$repo" && break
  fi
  [[ $try == 7 ]] && { status "error: can't fetch from GitHub"; exit 1; }
  echo "fetch failed (try $try), retrying in 5 min"; sleep 300
done

if [[ "${1:-}" == --dry-run ]]; then
  gh auth status && git -C "$repo" log --oneline -1 origin/dev \
    && git -C "$repo" push --dry-run origin origin/dev:refs/heads/dev \
    && [[ -r "$HOME/.config/snowdoku/asc.env" ]] && echo "dry run ok" || echo "dry run FAILED"; exit
fi

git -C "$repo" checkout --quiet --force --detach origin/dev && git -C "$repo" clean -qfdx \
  || { status "error: can't check out origin/dev"; exit 1; }
status "started $(git -C "$repo" log --oneline -1)"
"$repo/Scripts/nightly/nightly.sh"
