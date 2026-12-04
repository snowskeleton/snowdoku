#!/bin/bash
# revoke-dev-certs.sh: revoke every development certificate named "Created via
# API". xcodebuild -allowProvisioningUpdates makes one on every run on a fresh
# runner (it has no keychain to reuse), and the account allows only so many, so
# CI throws its own away: once before archiving (leftovers of a run that died)
# and once at the end. Never touches certificates made any other way (Xcode's,
# Developer ID, distribution). Uses asc.sh (same environment variables).
set -euo pipefail

ASC="$(dirname "$0")/asc.sh"

out=$("$ASC" GET '/v1/certificates?filter[certificateType]=DEVELOPMENT&limit=200&fields[certificates]=name')
status=$(tail -n1 <<<"$out")
[[ "$status" == 200 ]] || { echo "::warning::listing certificates failed ($status)"; exit 0; }

ids=$(sed '$d' <<<"$out" | python3 -I -c '
import sys, json
for c in json.load(sys.stdin)["data"]:
    if c["attributes"].get("name") == "Apple Development: Created via API":
        print(c["id"])
')

for id in $ids; do
  status=$("$ASC" DELETE "/v1/certificates/$id" | tail -n1)
  echo "revoke $id: $status"
done
[[ -n "$ids" ]] || echo "no API-created development certificates"
