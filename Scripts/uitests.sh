#!/bin/bash
# Runs the UI tests, one simulator after another, and says how long each took. The budget for the
# whole run is 5 minutes; see CLAUDE.md ("What the tests are for").
#
#   Scripts/uitests.sh               # build, then every UI test
#   Scripts/uitests.sh --no-build    # reuse the last build
#
# The smallest iPhone (SE, which it creates as "Snowdoku SE" if missing) runs everything; an iPad mini
# runs LayoutTests (portrait, then landscape), so the game screen's geometry is checked at both ends.
# SNOWDOKU_UI_PRIMARY / SNOWDOKU_UI_IPAD name other simulators (the nightly uses its own);
# SNOWDOKU_UI_SHUTDOWN=1 shuts each one down when its tests are done.
set -uo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build

DD="${SNOWDOKU_DD:-.build/xcode}"
PRIMARY="${SNOWDOKU_UI_PRIMARY:-Snowdoku SE}"         # an iPhone SE; made if missing
SIZES=("${SNOWDOKU_UI_IPAD:-iPad mini (A20 Pro)}")
args=(-project Snowdoku.xcodeproj -scheme Snowdoku -derivedDataPath "$DD")

if ! xcrun simctl list devices available | grep -q "$PRIMARY ("; then
    runtime=$(xcrun simctl list runtimes available | grep -o 'com.apple.CoreSimulator.SimRuntime.iOS-[0-9-]*' | tail -1)
    xcrun simctl create "$PRIMARY" com.apple.CoreSimulator.SimDeviceType.iPhone-SE-3rd-generation "$runtime" > /dev/null || exit 1
fi

start=$(date +%s)
if [[ "${1:-}" != "--no-build" ]]; then
    echo "Building…"
    xcodebuild build-for-testing "${args[@]}" -destination 'generic/platform=iOS Simulator' > .build/uitests-build.log 2>&1 \
        || { grep -E "error:" .build/uitests-build.log; echo "Build failed (log: .build/uitests-build.log)"; exit 1; }
    echo "Built in $(( $(date +%s) - start )) s"
fi

failed=0
run() {   # run <simulator> [-only-testing:…]
    local sim=$1; shift
    local t=$(date +%s)
    local log=".build/uitests-${sim//[^A-Za-z0-9]/}.log"
    xcodebuild test-without-building "${args[@]}" -destination "platform=iOS Simulator,name=$sim" "$@" > "$log" 2>&1
    local status=$?
    grep -E "^Test Case .*(passed|failed|skipped)|error:" "$log" | sed -E 's/^Test Case .-\[SnowdokuUITests\.//; s/\]. / /'
    echo "$sim: $(( $(date +%s) - t )) s$( ((status)) && echo ", FAILED (log: $log)")"
    ((status)) && failed=1
    [[ "${SNOWDOKU_UI_SHUTDOWN:-}" == 1 ]] && xcrun simctl shutdown "$sim" 2>/dev/null
    return 0
}

tests=$(date +%s)
run "$PRIMARY" -only-testing:SnowdokuUITests
for sim in "${SIZES[@]}"; do run "$sim" -only-testing:SnowdokuUITests/LayoutTests; done
total=$(( $(date +%s) - tests ))
echo "Tests: ${total} s (budget 300 s)$( ((total > 300)) && echo ' — OVER BUDGET: merge or cut a test before adding one')"
exit $failed
