#!/bin/bash
# with-asc-key.sh <command...>: run a command with the App Store Connect Admin
# key in its environment (ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_FILE), and
# ASC_KEY_READY=1. nightly.sh and upload.sh run themselves through it.
#
# ~/.config/snowdoku/asc.env holds the two IDs and ASC_KEY_SECRET, the key's
# name in Bitwarden Secrets Manager, never this public repo. xcodebuild needs
# the key as a file, so it goes in a temporary one only this user can read,
# deleted when the command ends. Without ASC_KEY_SECRET, asc.env's own
# ASC_KEY_FILE is used.
#
# Exits 3 if it can't get the key, otherwise with the command's status.
set -uo pipefail
(( $# )) || { echo "usage: with-asc-key.sh <command...>" >&2; exit 2; }

set -a; source "$HOME/.config/snowdoku/asc.env" || exit 3; set +a
[[ -n "${ASC_KEY_ID:-}" && -n "${ASC_ISSUER_ID:-}" ]] || { echo "asc.env needs ASC_KEY_ID and ASC_ISSUER_ID" >&2; exit 3; }

if [[ -n "${ASC_KEY_SECRET:-}" ]]; then
  dir=$(mktemp -d "${TMPDIR:-/tmp}/snowdoku-asc.XXXXXX") || exit 3 # mktemp makes it mode 700
  trap 'rm -rf "$dir"' EXIT
  trap 'exit 143' TERM; trap 'exit 130' INT; trap 'exit 129' HUP
  ASC_KEY_FILE="$dir/AuthKey.p8"
  for try in 1 2 3; do
    (umask 077; "$HOME/.local/bin/bws-get" "$ASC_KEY_SECRET" > "$ASC_KEY_FILE") && break
    [[ $try == 3 ]] && { echo "can't get $ASC_KEY_SECRET from Bitwarden" >&2; exit 3; }
    sleep 20
  done
fi
[[ -r "${ASC_KEY_FILE:-}" ]] || { echo "no key file: set ASC_KEY_SECRET in asc.env" >&2; exit 3; }
export ASC_KEY_FILE ASC_KEY_READY=1
"$@"
