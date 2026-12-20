#!/bin/bash
# install.sh: (re)install nugget's nightly launchd job from this folder. Copies
# start.sh out of the checkout (so the job doesn't depend on which branch is
# checked out), installs the plist in ~/Library/LaunchAgents and loads it.
# Run it again after changing start.sh or the plist.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
label=net.snowskeleton.snowdoku-nightly
dest="$HOME/Library/Application Support/snowdoku-nightly"
plist="$HOME/Library/LaunchAgents/$label.plist"

mkdir -p "$dest" "$HOME/Library/Logs/snowdoku-nightly"
cp "$here/start.sh" "$dest/start.sh"
chmod +x "$dest/start.sh"
sed "s#__HOME__#$HOME#g" "$here/$label.plist" > "$plist"
plutil -lint "$plist"

launchctl bootout "gui/$(id -u)/$label" 2>/dev/null || true
launchctl bootstrap "gui/$(id -u)" "$plist"
launchctl print "gui/$(id -u)/$label" | grep -E 'state|Hour|Minute' || true
echo "Installed $label: runs $dest/start.sh at 3:00."
