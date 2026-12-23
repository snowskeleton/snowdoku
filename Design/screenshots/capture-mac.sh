#!/bin/bash
# Captures the Mac App Store screenshots: every scene in scenes.tsv, in a 1440×900-point window, saved at 2880×1800
# (needs a Retina display, and the Screen Recording permission for whatever runs this).
#
#   Design/screenshots/capture-mac.sh           # build, then capture every scene
#   Design/screenshots/capture-mac.sh 02-hint   # only the scenes whose names start with 02-hint
#   NO_BUILD=1 Design/screenshots/capture-mac.sh
#
# Output: .build/screenshots/raw/mac/<scene>.png, ready for `upload.py mac`. The Debug build gets a bundle ID of its
# own (net.snowskeleton.snowdoku.screenshots), so it has its own sandbox container: each scene starts from fresh
# settings and saved games without touching the real app's. Don't delete that container's Library folder wholesale:
# macOS doesn't rebuild it, and the app then opens no window.
set -euo pipefail
cd "$(dirname "$0")/../.."

BID=net.snowskeleton.snowdoku.screenshots
OUT=${OUT:-.build/screenshots/raw/mac}
SCENES=${SCENES:-Design/screenshots/scenes.tsv}
SETTLE=${SETTLE:-8}
TOOLS=.build/screenshots/tools
want_scene=${1:-}

if [[ -z ${NO_BUILD:-} ]]; then
  echo "Building (Debug, macOS)…"
  nice -n 15 taskpolicy -b xcodebuild -project Snowdoku.xcodeproj -scheme Snowdoku -destination 'platform=macOS' \
    -derivedDataPath .build/xcode-mac-screenshots -jobs 4 -quiet build \
    CODE_SIGN_IDENTITY=- CODE_SIGN_ENTITLEMENTS= PRODUCT_BUNDLE_IDENTIFIER=$BID
fi
APP=$PWD/.build/xcode-mac-screenshots/Build/Products/Debug/Snowdoku.app
[[ -d $APP ]] || { echo "No build at $APP" >&2; exit 1; }
mkdir -p "$TOOLS" "$OUT"
for tool in winid flatten; do
  [[ $TOOLS/$tool -nt Design/screenshots/mac/$tool.swift ]] || swiftc -O -o "$TOOLS/$tool" "Design/screenshots/mac/$tool.swift"
done

# SwiftUI saves the main window's frame under this key. Passed as a launch argument, it sets the window's size:
# x y width height, then the screen's frame. Update it if the window's modifiers in SnowdokuApp change (run the app
# once, resize the window, and read the key from the container's preferences).
KEY='NSWindow Frame SwiftUI.WindowGroup<SwiftUI.ModifiedContent<SwiftUI.ModifiedContent<SwiftUI.ModifiedContent<SwiftUI.ModifiedContent<SwiftUI.ModifiedContent<SwiftUI.ModifiedContent<Snowdoku.WindowRoot, SwiftUI._EnvironmentKeyWritingModifier<Swift.Optional<Snowdoku.StatsStore>>>, SwiftUI._EnvironmentKeyWritingModifier<Swift.Optional<Snowdoku.CampaignProgress>>>, SwiftUI._TransactionModifier>, SwiftUI._TaskModifier2>, Snowdoku.Themed>, SwiftUI._PreferenceWritingModifier<SwiftUI.PreferredColorSchemeKey>>>-1-AppWindow-1'
FRAME="240 75 1440 900 0 0 1920 1050 "

while IFS=$'\t' read -r scene args || [[ -n $scene ]]; do
  [[ -z $scene || $scene == \#* ]] && continue
  [[ -n $want_scene && $scene != "$want_scene"* ]] && continue
  C=~/Library/Containers/$BID/Data
  if [[ -d $C/Library/Preferences ]]; then defaults delete "$C/Library/Preferences/$BID.plist" >/dev/null 2>&1 || true; fi
  rm -rf "$C/Library/Application Support/"* "$C/Library/Caches/"* "$C/Documents/"* "$C/tmp/"* \
    ~/Library/Saved\ Application\ State/"$BID".savedState 2>/dev/null || true
  # NSTreatUnknownArgumentsAsOpen NO: a bare word in a scene's arguments (tutorial0) would otherwise be opened as a
  # file, and AppKit then opens no window. No -noAds: the Mac has no ads, and a flag without a value would swallow
  # the next argument.
  # shellcheck disable=SC2086  # the scene's arguments are meant to split
  SNOWDOKU_SKIP_INTRO=1 "$APP/Contents/MacOS/Snowdoku" -NSTreatUnknownArgumentsAsOpen NO -appearance light \
    -"$KEY" "$FRAME" $args </dev/null >/dev/null 2>&1 &
  pid=$!
  sleep "$SETTLE"
  read -r wid _ _ < <("$TOOLS/winid" "$pid" | head -1) || true
  file="$OUT/$scene.png"
  if [[ -n ${wid:-} ]] && screencapture -x -o -l "$wid" "$file"; then
    "$TOOLS/flatten" "$file"
    got=$(sips -g pixelWidth -g pixelHeight "$file" | awk '/pixelWidth/{w=$2} /pixelHeight/{h=$2} END{print w "x" h}')
    [[ $got == 2880x1800 ]] || echo "  warning: $scene is $got, not 2880x1800" >&2
    echo "  $scene"
  else
    echo "  $scene: no window to capture" >&2
  fi
  kill "$pid" 2>/dev/null || true; wait "$pid" 2>/dev/null || true; sleep 2
done <"$SCENES"
echo "Saved to $OUT"
