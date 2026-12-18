#!/usr/bin/env bash
# preflight.sh - is exiftool available to strip AI attribution?
#
# Usage: preflight.sh [--quiet]
#
# Prints one row: "ok" or "missing", then where exiftool was found or the
# command that installs it on this system. Installs nothing. --quiet prints only when
# something is wrong.
#
# Exit codes: 0 ready; 2 usage; 3 exiftool is missing.
# This is not limited to macOS, so it does not use exit 4.
set -eu
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
. "$SCRIPT_DIR/lib/common.sh"

quiet=0
while [ $# -gt 0 ]; do
    case "$1" in
        --quiet) quiet=1; shift ;;
        *) echo "usage: preflight.sh [--quiet]" >&2; exit 2 ;;
    esac
done

if have exiftool; then
    if [ "$quiet" = 0 ]; then
        printf 'ok       %-10s %s\n' "exiftool" "$(command -v exiftool)"
        echo "preflight: ready"
    fi
    exit 0
fi
printf 'missing  %-10s %s\n' "exiftool" "$(install_hint)"
echo "preflight: not ready, exiftool is missing. Run the install command shown, then try again."
exit 3
