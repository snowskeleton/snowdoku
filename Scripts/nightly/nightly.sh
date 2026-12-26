#!/bin/bash
# nightly.sh: nugget's nightly TestFlight build of dev, all on this Mac.
# launch.sh (installed by install.sh, run by launchd at 3:00) updates a clone in
# ~/.snowdoku-nightly/repo to origin/dev and runs this from it.
#
# First, if the newest build-<N> tag isn't in App Store Connect for iOS or macOS
# (an upload that failed, or a tag pushed by hand), upload it for those. Then, if dev has commits since
# the newest build-<N> tag: run the whole test suite
# (.github/scripts/tests.sh --all), merge the note files added since that tag
# (.github/scripts/build_notes.py), tag the commit build-<N+1> with them, push
# the tag, and upload it (upload.sh). Writes one line to
# ~/Library/Logs/snowdoku-nightly/status: skipped, uploaded <tag>, or
# failed <step> (details in nightly.log next to it).
set -uo pipefail

STATUS="$HOME/Library/Logs/snowdoku-nightly/status"
status() { echo "$(date '+%F %T') $*" > "$STATUS"; echo "$(date '+%F %T') status: $*"; }
fail() { status "failed $*"; exit 1; }

cd "$(dirname "$0")/../.."
sha=$(git rev-parse HEAD)
last=$(git tag -l 'build-*' | grep -E '^build-[0-9]+$' | sort -t- -k2 -n | tail -1)
if [[ -z "${ASC_KEY_READY:-}" ]]; then
  # Run this again with the App Store Connect key, deleted when that run ends.
  Scripts/nightly/with-asc-key.sh Scripts/nightly/nightly.sh; code=$?
  (( code == 3 )) && fail "getting the App Store Connect key"
  exit "$code"
fi

# Is build <N> in App Store Connect for <IOS|MAC_OS>? 0 yes, 1 no, 2 couldn't tell.
in_asc() {
  local out
  out=$(.github/scripts/asc.sh GET "/v1/builds?filter[app]=6839805704&filter[version]=$1&filter[preReleaseVersion.platform]=$2&limit=1&fields[builds]=version") || return 2
  [[ "$(tail -n1 <<<"$out")" == 200 ]] || return 2
  sed '$d' <<<"$out" | python3 -I -c 'import sys, json; sys.exit(0 if json.load(sys.stdin)["data"] else 1)'
}
missing=()
for p in ios macos; do
  [[ $p == ios ]] && asc_platform=IOS || asc_platform=MAC_OS
  in_asc "${last#build-}" "$asc_platform"; case $? in
    0) ;;
    1) missing+=("$p") ;;
    *) fail "checking App Store Connect for $last ($p)" ;;
  esac
done
if (( ${#missing[@]} )); then
  echo "== $last was never uploaded for ${missing[*]}; uploading it first"
  git checkout --quiet --detach "$last" || fail "checkout $last"
  Scripts/nightly/upload.sh "$last" "${missing[@]}" || fail "upload $last (${missing[*]})"
  git checkout --quiet --detach "$sha"
fi

if [[ -z "$(git rev-list "$last..HEAD")" ]]; then
  status "skipped: no changes on dev since $last"; exit 0
fi
build=$(( ${last#build-} + 1 ))
version=$(sed -nE 's/^ *MARKETING_VERSION: *"?([0-9.]+)"?.*/\1/p' project.yml | head -1)
echo "Building $build ($version) from $sha, changes since $last."

echo "== Tests"
# Simulators of its own: another session running tests or the app on a shared
# one kills this run's test host. Shut down afterwards (this Mac manages only
# about 3 booted simulators at once).
runtime=$(xcrun simctl list runtimes available | grep -o 'com.apple.CoreSimulator.SimRuntime.iOS-[0-9-]*' | tail -1)
sim() { # sim <name> <device type>
  xcrun simctl list devices available | grep -q "^ *$1 (" \
    || xcrun simctl create "$1" "com.apple.CoreSimulator.SimDeviceType.$2" "$runtime" > /dev/null
}
sim "Nightly iPhone" iPhone-18-Pro && sim "Nightly SE" iPhone-SE-3rd-generation && sim "Nightly iPad mini" iPad-mini-A20-Pro \
  || fail "creating simulators"
shutdown_sims() { for s in "Nightly iPhone" "Nightly SE" "Nightly iPad mini"; do xcrun simctl shutdown "$s" 2>/dev/null; done; }
trap shutdown_sims EXIT
export SNOWDOKU_DEST="platform=iOS Simulator,name=Nightly iPhone"
export SNOWDOKU_UI_PRIMARY="Nightly SE" SNOWDOKU_UI_IPAD="Nightly iPad mini" SNOWDOKU_UI_SHUTDOWN=1
export SNOWDOKU_FULL_SPEED=1
export SNOWDOKU_DD="$HOME/Library/Caches/snowdoku-nightly/DerivedData"
export SNOWDOKU_ENGINE_BUILD="$HOME/Library/Caches/snowdoku-nightly/engine"
.github/scripts/tests.sh --all || fail "tests (build $build, $sha)"
shutdown_sims

echo "== Tag"
notes=$(mktemp)
python3 -I .github/scripts/build_notes.py "$last" > "$notes" || fail "notes (build $build)"
{ printf 'TestFlight build %s (%s)\n\n' "$build" "$version"; cat "$notes"; } > "$notes.tag"
cat "$notes.tag"
git tag -a "build-$build" -F "$notes.tag" || fail "tag build-$build"
git push origin "build-$build" || fail "push build-$build"

echo "== Upload"
Scripts/nightly/upload.sh "build-$build" || fail "upload build-$build"
status "uploaded build-$build ($version)"
