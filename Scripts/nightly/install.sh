#!/bin/bash
# install.sh: (re)install nugget's nightly launchd jobs:
#   net.snowskeleton.snowdoku-nightly    launch.sh at 3:00 (the nightly build)
#   net.snowskeleton.snowdoku-dashboard  dashboard.py every minute, which writes
#     ~/Library/Logs/snowdoku-nightly/index.html; "Snowdoku builds" on the
#     Desktop opens it in Safari
# Copies launch.sh and dashboard.py to ~/.snowdoku-nightly/. Needed only when
# one of those or a plist changes: nightly.sh and upload.sh run from the
# nightly clone, at origin/dev.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
mkdir -p "$HOME/.snowdoku-nightly" "$HOME/Library/Logs/snowdoku-nightly"
cp "$here/launch.sh" "$here/dashboard.py" "$HOME/.snowdoku-nightly/"
chmod +x "$HOME/.snowdoku-nightly/launch.sh"
[[ -f "$HOME/.config/snowdoku/asc.env" ]] || echo "warning: no ~/.config/snowdoku/asc.env; uploads will fail"

for label in net.snowskeleton.snowdoku-nightly net.snowskeleton.snowdoku-dashboard; do
  plist="$HOME/Library/LaunchAgents/$label.plist"
  sed "s#__HOME__#$HOME#g" "$here/$label.plist" > "$plist"
  plutil -lint "$plist" > /dev/null
  launchctl bootout "gui/$(id -u)/$label" 2>/dev/null || true
  launchctl bootstrap "gui/$(id -u)" "$plist"
  echo "Loaded $label"
done

# Desktop shortcut to the page.
cat > "$HOME/Desktop/Snowdoku builds.webloc" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict><key>URL</key><string>file://$HOME/Library/Logs/snowdoku-nightly/index.html</string></dict></plist>
PLIST
echo "Desktop shortcut: ~/Desktop/Snowdoku builds.webloc"
