#!/bin/bash
# Captures the App Store screenshots on the simulator: every scene in scenes.tsv, on a 6.9" iPhone and a 13" iPad
# (the two sizes App Store Connect requires; it scales them down for smaller devices).
#
#   Design/screenshots/capture.sh                 # build, then capture every scene on both devices
#   Design/screenshots/capture.sh iphone 02-hint  # one device, only the scenes whose names start with 02-hint
#   NO_BUILD=1 Design/screenshots/capture.sh      # reuse the last Debug build
#   SCENES=<file> OUT=<dir> NO_BUILD=1 Design/screenshots/capture.sh iphone   # try other scenes without touching the set
#   Design/screenshots/capture.sh duo             # the iPhone Duo unfolded, upright; duo-landscape lies it down
#
# The Duo runs only when named: App Store Connect has no screenshot size for it (its main screen, 2007x2853, is
# closest to the 11" iPad's 1668x2388), so upload.py doesn't take it either.
#
# Output: .build/screenshots/raw/<device>/<scene>.png. The script makes its own simulators ("Snowdoku Screenshots …"),
# so the clock can be set to 12-hour (this Mac forces 24-hour, which the status bar would copy) without touching
# the simulators the tests use. Drills, campaign puzzles and -demo games are picked at random, so the boards differ
# from run to run; the screens don't.
set -euo pipefail
cd "$(dirname "$0")/../.."

BUNDLE=net.snowskeleton.snowdoku
# The newest iOS runtime installed (Xcode updates replace them, so a fixed one goes missing).
RUNTIME=$(xcrun simctl list runtimes -j | python3 -c '
import json, sys
rs = [r for r in json.load(sys.stdin)["runtimes"] if r["platform"] == "iOS" and r["isAvailable"]]
print(max(rs, key=lambda r: [int(x) for x in r["version"].split(".")])["identifier"])')
OUT=${OUT:-.build/screenshots/raw}
SCENES=${SCENES:-Design/screenshots/scenes.tsv}   # SCENES=<file> tries other scenes
SETTLE=${SETTLE:-7}   # seconds from launch to screenshot

# name | simulator name | device type | expected size | screen to capture (a Duo has two) | orientation
DEVICES=(
  "iphone|Snowdoku Screenshots iPhone|com.apple.CoreSimulator.SimDeviceType.iPhone-18-Pro-Max|1320x2868"
  "ipad|Snowdoku Screenshots iPad|com.apple.CoreSimulator.SimDeviceType.iPad-Pro-13-inch-M5-12GB|2064x2752"
)
ON_REQUEST=(   # only when named
  "duo|Snowdoku Screenshots Duo|com.apple.CoreSimulator.SimDeviceType.iPhone-Duo|2007x2853|LCD-1|portrait"
  "duo-landscape|Snowdoku Screenshots Duo|com.apple.CoreSimulator.SimDeviceType.iPhone-Duo|2853x2007|LCD-1|landscape"
)

want_device=${1:-}
want_scene=${2:-}

if [[ -z ${NO_BUILD:-} ]]; then
  echo "Building (Debug, simulator, with the UI tests for the iPad's setup)…"
  nice -n 15 taskpolicy -b xcodebuild -project Snowdoku.xcodeproj -scheme Snowdoku \
    -destination 'generic/platform=iOS Simulator' -derivedDataPath .build/xcode -jobs 4 -quiet ARCHS=arm64 build-for-testing
fi
APP=.build/xcode/Build/Products/Debug-iphonesimulator/Snowdoku.app
[[ -d $APP ]] || { echo "No build at $APP" >&2; exit 1; }

udid_of() {
  xcrun simctl list devices -j | python3 -c '
import json, sys
name = sys.argv[1]
for devs in json.load(sys.stdin)["devices"].values():
    for d in devs:
        if d["name"] == name and d.get("isAvailable", True): print(d["udid"]); sys.exit()' "$1"
}

prepare() {  # simulator name, device type, orientation → prints the booted simulator's UDID
  local udid; udid=$(udid_of "$1")
  if [[ -z $udid ]]; then
    udid=$(xcrun simctl create "$1" "$2" "$RUNTIME")
    xcrun simctl boot "$udid"; xcrun simctl bootstatus "$udid" -b >/dev/null
    xcrun simctl spawn "$udid" defaults write -g AppleICUForce24HourTime -bool false
    xcrun simctl spawn "$udid" defaults write -g AppleLocale en_US
    xcrun simctl spawn "$udid" defaults write -g AppleLanguages -array en-US
    xcrun simctl shutdown "$udid"   # the clock format takes effect on the next boot
  fi
  xcrun simctl boot "$udid" 2>/dev/null || true
  xcrun simctl bootstatus "$udid" -b >/dev/null
  # iPads open apps in resizable windows (the app's name in the status bar, resize handles in the corners) until
  # Settings says Full Screen Apps. No defaults key holds that, so a UI test picks it, once per simulator.
  local marker=~/Library/Developer/CoreSimulator/Devices/$udid/data/.snowdoku-full-screen
  if [[ $2 == *iPad* && ! -e $marker ]]; then
    TEST_RUNNER_SNOWDOKU_SCREENSHOT_SETUP=1 nice -n 15 taskpolicy -b xcodebuild test-without-building \
      -project Snowdoku.xcodeproj -scheme Snowdoku -destination "id=$udid" -derivedDataPath .build/xcode \
      -only-testing:SnowdokuUITests/ScreenshotSetupTests -quiet >&2
    touch "$marker"
  fi
  # The Duo boots folded, on its cover screen. Only a UI test can open the hinge, and every boot folds it again.
  if [[ $2 == *Duo* ]]; then
    TEST_RUNNER_SNOWDOKU_SCREENSHOT_SETUP=1 TEST_RUNNER_SNOWDOKU_SCREENSHOT_ORIENTATION=$3 \
      nice -n 15 taskpolicy -b xcodebuild test-without-building \
      -project Snowdoku.xcodeproj -scheme Snowdoku -destination "id=$udid" -derivedDataPath .build/xcode \
      -only-testing:SnowdokuUITests/ScreenshotSetupTests/testUnfold -quiet >&2
  fi
  xcrun simctl ui "$udid" appearance light
  xcrun simctl status_bar "$udid" override --time 9:41 --dataNetwork wifi --wifiMode active --wifiBars 3 \
    --cellularMode active --cellularBars 4 --operatorName "" --batteryState discharging --batteryLevel 100
  echo "$udid"
}

for dev in "${DEVICES[@]}" "${ON_REQUEST[@]}"; do
  IFS='|' read -r key name type size display orientation <<<"$dev"
  if [[ -n $want_device ]]; then [[ $want_device == "$key" ]] || continue
  else [[ " ${DEVICES[*]} " == *" $dev "* ]] || continue; fi
  echo "== $key ($name)"
  udid=$(prepare "$name" "$type" "$orientation")
  mkdir -p "$OUT/$key"
  while IFS=$'\t' read -r scene args || [[ -n $scene ]]; do
    [[ -z $scene || $scene == \#* ]] && continue
    [[ -n $want_scene && $scene != "$want_scene"* ]] && continue
    xcrun simctl terminate "$udid" "$BUNDLE" 2>/dev/null || true
    xcrun simctl uninstall "$udid" "$BUNDLE" 2>/dev/null || true
    xcrun simctl install "$udid" "$APP"
    # SKIP_INTRO: the first-launch Smart Entry introduction. -noAds: Debug would reserve a test banner's space.
    # shellcheck disable=SC2086  # the scene's arguments are meant to split
    SIMCTL_CHILD_SNOWDOKU_SKIP_INTRO=1 xcrun simctl launch "$udid" "$BUNDLE" -noAds $args >/dev/null
    sleep "$SETTLE"
    file="$OUT/$key/$scene.png"
    xcrun simctl io "$udid" screenshot ${display:+--display="$display"} "$file" >/dev/null 2>&1
    got=$(sips -g pixelWidth -g pixelHeight "$file" | awk '/pixelWidth/{w=$2} /pixelHeight/{h=$2} END{print w "x" h}')
    [[ $got == "$size" ]] || echo "  warning: $scene is $got, App Store Connect wants $size" >&2
    echo "  $scene"
  done <"$SCENES"
  xcrun simctl terminate "$udid" "$BUNDLE" 2>/dev/null || true
  xcrun simctl shutdown "$udid"
done
echo "Saved to $OUT"
