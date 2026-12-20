#!/bin/bash
# install.sh: (re)install nugget's nightly launchd job. Copies launch.sh to
# ~/.snowdoku-nightly/, installs the plist in ~/Library/LaunchAgents and loads
# it. Needed only when launch.sh or the plist change: nightly.sh and upload.sh
# run from the nightly clone, at origin/dev.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
label=net.snowskeleton.snowdoku-nightly
plist="$HOME/Library/LaunchAgents/$label.plist"

mkdir -p "$HOME/.snowdoku-nightly" "$HOME/Library/Logs/snowdoku-nightly"
cp "$here/launch.sh" "$HOME/.snowdoku-nightly/launch.sh"
chmod +x "$HOME/.snowdoku-nightly/launch.sh"
sed "s#__HOME__#$HOME#g" "$here/$label.plist" > "$plist"
plutil -lint "$plist"
[[ -f "$HOME/.config/snowdoku/asc.env" ]] || echo "warning: no ~/.config/snowdoku/asc.env; uploads will fail"

launchctl bootout "gui/$(id -u)/$label" 2>/dev/null || true
launchctl bootstrap "gui/$(id -u)" "$plist"
echo "Installed $label: runs ~/.snowdoku-nightly/launch.sh at 3:00."
