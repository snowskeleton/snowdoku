#!/bin/bash
# report-admin-key.sh [--remove]: write the report server's admin key from
# Bitwarden Secrets Manager to the gitignored Config/Secrets.xcconfig, for the
# next Debug build (ReportAdmin). That build's first launch saves the key to
# the iCloud Keychain, where every later build finds it, so remove the file
# afterwards with --remove. Needed again only when the key changes, or after
# "forget" in the app.
set -euo pipefail
file="$(cd "$(dirname "$0")/.." && pwd)/Config/Secrets.xcconfig"
case "${1:-}" in
  --remove) rm -f "$file"; echo "Removed $file" ;;
  "")
    key=$("$HOME/.local/bin/bws-get" SNOWDOKU_REPORT_ADMIN_TOKEN)
    rm -f "$file"
    (umask 077; printf 'SNOWDOKU_REPORT_ADMIN_TOKEN = %s\n' "$key" > "$file")
    echo "Wrote $file. Build and launch Debug once, then run this with --remove." ;;
  *) echo "usage: report-admin-key.sh [--remove]" >&2; exit 2 ;;
esac
