#!/bin/bash
# upload.sh build-<N> [ios] [macos]: archive the checked-out build-<N> tag for
# iOS and macOS (both by default) on this Mac, upload each to TestFlight, set
# What to Test and give it to the external testers. Both platforms share the
# build number. nightly.sh runs it after tagging; it also works by hand, from a
# clean checkout at the tag (git checkout build-<N>).
#
# The App Store Connect Admin key comes from Bitwarden through with-asc-key.sh,
# never this public repo. The archive signs with this Mac's own development certificate.
set -euo pipefail

tag="${1:?usage: upload.sh build-<N> [ios] [macos]}"
build="${tag#build-}"
[[ "$tag" == build-* && "$build" =~ ^[0-9]+$ ]] || { echo "$tag is not build-<number>" >&2; exit 2; }
shift
platforms=("$@"); (( ${#platforms[@]} )) || platforms=(ios macos)
for p in "${platforms[@]}"; do [[ "$p" == ios || "$p" == macos ]] || { echo "unknown platform $p (ios or macos)" >&2; exit 2; }; done

cd "$(dirname "$0")/../.."
[[ "$(git rev-parse HEAD)" == "$(git rev-parse "$tag^{commit}")" ]] || { echo "check out $tag first" >&2; exit 2; }
[[ -z "$(git status --porcelain --untracked-files=no)" ]] || { echo "the checkout has changes" >&2; exit 2; }
git fetch --quiet --force --tags origin
git merge-base --is-ancestor HEAD origin/dev || git merge-base --is-ancestor HEAD origin/main \
  || { echo "$tag is on neither dev nor main" >&2; exit 2; }

[[ -n "${ASC_KEY_READY:-}" ]] || exec Scripts/nightly/with-asc-key.sh Scripts/nightly/upload.sh "$tag" "${platforms[@]}"
: "${ASC_KEY_ID:?}" "${ASC_ISSUER_ID:?}" "${ASC_KEY_FILE:?}"
key=(-authenticationKeyPath "$ASC_KEY_FILE" -authenticationKeyID "$ASC_KEY_ID" -authenticationKeyIssuerID "$ASC_ISSUER_ID")

work="$HOME/Library/Caches/snowdoku-nightly/upload-$build"
rm -rf "$work"; mkdir -p "$work"
export RUNNER_TEMP="$work" # testflight.sh keeps its files there

# A Mac without its own certificate makes one ("Created via API") per archive,
# and the account caps them: throw any away at the end.
trap 'bash .github/scripts/revoke-dev-certs.sh || true' EXIT

# What to Test: this tag's body, then earlier builds of the same major version.
python3 -I .github/scripts/compose_notes.py "$tag" > "$work/notes.txt"
echo "What to Test:"; cat "$work/notes.txt"

upload() { # upload <ios|macos>
  local p=$1 dest asc_platform
  case "$p" in
    ios) dest='generic/platform=iOS'; asc_platform=IOS ;;
    macos) dest='generic/platform=macOS'; asc_platform=MAC_OS ;;
  esac
  echo "== Archive $tag ($p)"
  xcodebuild archive -project Snowdoku.xcodeproj -scheme Snowdoku \
    -destination "$dest" \
    -archivePath "$work/Snowdoku-$p.xcarchive" \
    -derivedDataPath "$HOME/Library/Caches/snowdoku-nightly/archive-dd-$p" \
    -allowProvisioningUpdates "${key[@]}" \
    CURRENT_PROJECT_VERSION="$build" > "$work/archive-$p.log" 2>&1 \
    || { grep -E 'error:' "$work/archive-$p.log" | head -20; echo "archive failed (log: $work/archive-$p.log)"; return 1; }

  echo "== Upload ($p)"
  xcodebuild -exportArchive \
    -archivePath "$work/Snowdoku-$p.xcarchive" \
    -exportOptionsPlist ExportOptions.plist \
    -exportPath "$work/export-$p" \
    -allowProvisioningUpdates "${key[@]}" > "$work/export-$p.log" 2>&1 \
    || { grep -E 'error' "$work/export-$p.log" | head -20; echo "upload failed (log: $work/export-$p.log)"; return 1; }

  echo "== Give it to testers ($p)"
  bash .github/scripts/testflight.sh "$build" "$work/notes.txt" "$asc_platform" || return 1
  rm -rf "$work/Snowdoku-$p.xcarchive" "$work/export-$p"
}

# One platform failing doesn't stop the other; the run still fails at the end.
failed=()
for p in "${platforms[@]}"; do upload "$p" || failed+=("$p"); done
(( ${#failed[@]} == 0 )) || { echo "failed: ${failed[*]}" >&2; exit 1; }
echo "Uploaded $tag (${platforms[*]})."
