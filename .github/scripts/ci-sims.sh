#!/bin/bash
# ci-sims.sh start|stop
#
# nugget's CI simulators ("CI iPhone", "CI SE", "CI iPad mini"), used only by
# tests.yml, so a run never shares a simulator with someone working on nugget
# (who uses iPhone 18 Pro and Snowdoku SE) or with the nightly (Nightly ...).
#
#   start  ends whatever a cancelled or stuck run left behind (its xcodebuild,
#          which a cancel doesn't always stop, and its simulators, where a
#          frozen test app makes every later run wait), then creates the
#          simulators if they're missing.
#   stop   the same cleanup, after a run (this Mac manages only about 3
#          booted simulators at once).
#
# The xcodebuilds it ends are only CI's: those using its DerivedData.
set -uo pipefail

sims=("CI iPhone" "CI SE" "CI iPad mini")
dd="$HOME/Library/Caches/snowdoku-ci/DerivedData"

cleanup() {
  pkill -f "xcodebuild .*-derivedDataPath $dd" && sleep 3
  pkill -9 -f "xcodebuild .*-derivedDataPath $dd"
  for s in "${sims[@]}"; do xcrun simctl shutdown "$s" 2>/dev/null; done
  return 0
}

case "${1:-}" in
  start)
    cleanup
    runtime=$(xcrun simctl list runtimes available | grep -o 'com.apple.CoreSimulator.SimRuntime.iOS-[0-9-]*' | tail -1)
    create() { # create <name> <device type>
      xcrun simctl list devices available | grep -q "^ *$1 (" \
        || xcrun simctl create "$1" "com.apple.CoreSimulator.SimDeviceType.$2" "$runtime" > /dev/null
    }
    create "CI iPhone" iPhone-18-Pro && create "CI SE" iPhone-SE-3rd-generation && create "CI iPad mini" iPad-mini-A20-Pro
    ;;
  stop) cleanup ;;
  *) sed -n '2,16s/^# \{0,1\}//p' "$0"; exit 2 ;;
esac
