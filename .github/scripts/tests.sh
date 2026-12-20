#!/bin/bash
# tests.sh [--post] [--ui] [--all] [--base <ref>]
#
# Runs the tests a change needs, on this Mac:
#   - the app's logic tests (SnowdokuTests) on the iPhone 18 Pro simulator,
#     with the photo import tests (ImageImportTests) only when App/Import/ or
#     their pictures changed;
#   - the engine tests, only when the engine or its bundled data changed;
#   - a macOS build.
# "Changed" means since the merge base with --base (default origin/dev).
#
#   --ui           also the UI tests (Scripts/uitests.sh: iPhone SE, iPad mini)
#   --all          everything: engine, photo import and UI tests (the nightly)
#   --post         report the result on GitHub as commit statuses for HEAD:
#                  "Logic tests" (required to merge a PR into dev) and, with
#                  --ui, "UI tests". Needs a clean tree pushed to GitHub.
#
# On this laptop it stays within the daytime limits from CLAUDE.md (4 cores,
# background QoS, one test worker). In GitHub Actions or with
# SNOWDOKU_FULL_SPEED=1 it uses the whole machine.
# SNOWDOKU_DD / SNOWDOKU_ENGINE_BUILD move DerivedData and the engine's build
# folder; SNOWDOKU_DEST overrides the logic tests' simulator.
set -euo pipefail

post=false ui="" all=false base=origin/dev
while [[ $# -gt 0 ]]; do
  case "$1" in
    --post) post=true ;;
    --ui) ui=true ;;
    --all) all=true; ui=true ;;
    --base) base="$2"; shift ;;
    *) sed -n '2,22s/^# \{0,1\}//p' "$0"; exit 2 ;;
  esac
  shift
done

cd "$(git rev-parse --show-toplevel)"
sha=$(git rev-parse HEAD)
repo=snowskeleton/snowdoku
dd="${SNOWDOKU_DD:-.build/xcode}"
engine_build="${SNOWDOKU_ENGINE_BUILD:-Engine/.build}"
dest="${SNOWDOKU_DEST:-platform=iOS Simulator,name=iPhone 18 Pro}"
host=$(hostname -s)

if [[ "${GITHUB_ACTIONS:-}" == true || "${SNOWDOKU_FULL_SPEED:-}" == 1 ]]; then
  gentle=() jobs=() swift_jobs=()
else
  gentle=(nice -n 15 taskpolicy -b) jobs=(-jobs 4) swift_jobs=(-j 4 --no-parallel)
fi

# --- What changed -----------------------------------------------------------
engine=true vision=true
if ! $all; then
  if mb=$(git merge-base HEAD "$base" 2>/dev/null); then
    files=$(git diff --name-only "$mb" HEAD)
    grep -qE '^(Engine/(Sources|Tests)/|Engine/Package|App/Resources/(Puzzles\.tsv|Campaign\.json|Drills\.json)$|\.github/scripts/tests\.sh$)' <<<"$files" || engine=false
    grep -qE '^(App/Import/|AppTests/(ImageImportTests\.swift|SudokuPicture\.swift|Fixtures/)|\.github/scripts/tests\.sh$)' <<<"$files" || vision=false
  else
    echo "No merge base with $base; running everything." >&2
  fi
fi

# --- Reporting --------------------------------------------------------------
status() { # status <context> <state> <description>
  $post || return 0
  local url=()
  [[ -n "${GITHUB_RUN_ID:-}" ]] && url=(-f target_url="$GITHUB_SERVER_URL/$GITHUB_REPOSITORY/actions/runs/$GITHUB_RUN_ID")
  gh api -X POST "repos/$repo/statuses/$sha" -f state="$2" -f context="$1" -f description="${3:0:140}" ${url[@]+"${url[@]}"} > /dev/null
}

if $post; then
  [[ -z "$(git status --porcelain)" ]] || { echo "--post needs a clean tree (untracked files too): the result must be for exactly $sha." >&2; exit 2; }
  if [[ "${GITHUB_ACTIONS:-}" != true ]]; then
    git fetch -q origin
    [[ -n "$(git branch -r --contains "$sha")" ]] || { echo "--post needs $sha pushed to GitHub first." >&2; exit 2; }
  fi
fi

ran=()
step=""
finish() {
  local code=$?
  if [[ $code -ne 0 ]]; then
    echo "FAILED: $step" >&2
    if [[ "$step" == "UI tests" ]]; then
      status "UI tests" failure "Failed on $host"
    else
      status "Logic tests" failure "Failed on $host: $step"
      [[ -n "$ui" ]] && status "UI tests" error "Not run: logic tests failed"
    fi
  fi
  exit $code
}
trap finish EXIT

status "Logic tests" pending "Running on $host"
[[ -n "$ui" ]] && status "UI tests" pending "Waiting for the logic tests on $host"

# --- Engine -----------------------------------------------------------------
if $engine; then
  step="engine tests"; echo "== Engine tests"
  ${gentle[@]+"${gentle[@]}"} swift test -c release --package-path Engine --scratch-path "$engine_build" ${swift_jobs[@]+"${swift_jobs[@]}"}
  ran+=(engine)
fi

# --- App ----------------------------------------------------------------------
xc=(xcodebuild -project Snowdoku.xcodeproj -scheme Snowdoku -derivedDataPath "$dd" -quiet)

# One build for both: the UI tests' simulators differ from the logic tests'.
step="iOS build"; echo "== Build for testing (iOS)"
${gentle[@]+"${gentle[@]}"} "${xc[@]}" build-for-testing -destination 'generic/platform=iOS Simulator' ${jobs[@]+"${jobs[@]}"}

step="logic tests"; echo "== Logic tests"
skip=()
$vision || skip=(-skip-testing:SnowdokuTests/ImageImportTests)
${gentle[@]+"${gentle[@]}"} "${xc[@]}" test-without-building -destination "$dest" -only-testing:SnowdokuTests ${skip[@]+"${skip[@]}"} -parallel-testing-enabled NO
ran+=(logic)
$vision && ran+=("photo import")

step="macOS build"; echo "== Build (macOS)"
${gentle[@]+"${gentle[@]}"} "${xc[@]}" build -destination 'platform=macOS' ${jobs[@]+"${jobs[@]}"} CODE_SIGN_IDENTITY=- CODE_SIGN_ENTITLEMENTS=
ran+=("macOS build")

status "Logic tests" success "Passed on $host: $(IFS=,; echo "${ran[*]}" | sed 's/,/, /g')"
echo "Logic tests passed: ${ran[*]}"

# --- UI -----------------------------------------------------------------------
if [[ -n "$ui" ]]; then
  step="UI tests"; echo "== UI tests"
  status "UI tests" pending "Running on $host"
  SNOWDOKU_DD="$dd" ${gentle[@]+"${gentle[@]}"} Scripts/uitests.sh --no-build
  status "UI tests" success "Passed on $host"
fi
step=""
