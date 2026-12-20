#!/bin/bash
# upload.sh build-<N>: archive the checked-out build-<N> tag for iOS on this
# Mac, upload it to TestFlight, set What to Test and give it to the external
# testers. nightly.sh runs it after tagging; it also works by hand, from a
# clean checkout at the tag (git checkout build-<N>).
#
# The App Store Connect Admin key comes from ~/.config/snowdoku/asc.env
# (ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_FILE), never this public repo. The
# archive signs with this Mac's own development certificate.
set -euo pipefail

tag="${1:?usage: upload.sh build-<N>}"
build="${tag#build-}"
[[ "$tag" == build-* && "$build" =~ ^[0-9]+$ ]] || { echo "$tag is not build-<number>" >&2; exit 2; }

cd "$(git rev-parse --show-toplevel)"
[[ "$(git rev-parse HEAD)" == "$(git rev-parse "$tag^{commit}")" ]] || { echo "check out $tag first" >&2; exit 2; }
[[ -z "$(git status --porcelain --untracked-files=no)" ]] || { echo "the checkout has changes" >&2; exit 2; }
git fetch --quiet --force --tags origin
git merge-base --is-ancestor HEAD origin/dev || git merge-base --is-ancestor HEAD origin/main \
  || { echo "$tag is on neither dev nor main" >&2; exit 2; }

set -a; source "$HOME/.config/snowdoku/asc.env"; set +a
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

echo "== Archive $tag"
xcodebuild archive -project Snowdoku.xcodeproj -scheme Snowdoku \
  -destination 'generic/platform=iOS' \
  -archivePath "$work/Snowdoku.xcarchive" \
  -derivedDataPath "$HOME/Library/Caches/snowdoku-nightly/archive-dd" \
  -allowProvisioningUpdates "${key[@]}" \
  CURRENT_PROJECT_VERSION="$build" > "$work/archive.log" 2>&1 \
  || { grep -E 'error:' "$work/archive.log" | head -20; echo "archive failed (log: $work/archive.log)"; exit 1; }

echo "== Upload"
xcodebuild -exportArchive \
  -archivePath "$work/Snowdoku.xcarchive" \
  -exportOptionsPlist ExportOptions.plist \
  -exportPath "$work/export" \
  -allowProvisioningUpdates "${key[@]}" > "$work/export.log" 2>&1 \
  || { grep -E 'error' "$work/export.log" | head -20; echo "upload failed (log: $work/export.log)"; exit 1; }

echo "== Give it to testers"
bash .github/scripts/testflight.sh "$build" "$work/notes.txt"
rm -rf "$work/Snowdoku.xcarchive" "$work/export"
echo "Uploaded $tag."
