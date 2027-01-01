#!/usr/bin/env bash
# Invalid arguments must exit 2, print the usage and start nothing.
set -uo pipefail
cd "$(dirname "$0")/.."
fail=0

check() {
    local out rc
    out=$(./bump.sh "$@" 2>&1); rc=$?
    if [ "$rc" -eq 2 ] && [[ $out == *Usage:* ]]; then
        echo "ok: bump.sh $*"
    else
        echo "FAIL: bump.sh $* (exit $rc): $out"; fail=1
    fi
}

check
check build
check build 43
check bogus
if [ -e logs/43 ]; then echo "FAIL: logs/43 was created"; fail=1; fi
exit $fail
