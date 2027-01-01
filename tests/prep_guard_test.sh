#!/usr/bin/env bash
# prep must not discard local work in the dist-git clone. Runs offline in a sandbox.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.com GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.com

git init -q -b rawhide "$tmp/distgit"
echo 'Version: 1' > "$tmp/distgit/darktable.spec"
git -C "$tmp/distgit" add . && git -C "$tmp/distgit" commit -q -m base
mkdir -p "$tmp/w/patches"
cp "$root/bump.sh" "$tmp/w/"
git -C "$tmp/distgit" rev-parse HEAD > "$tmp/w/patches/BASE"
git clone -q "$tmp/distgit" "$tmp/w/darktable"

fail=0
expect_refusal() {
    local out rc=0
    out=$(DISTGIT=$tmp/distgit "$tmp/w/bump.sh" prep 2>&1) || rc=$?
    if [ "$rc" -eq 1 ] && [[ $out == *"$1"* ]]; then echo "ok: refuses: $1"
    else echo "FAIL: expected refusal '$1' (exit $rc): $out"; fail=1; fi
}

echo 'local edit' >> "$tmp/w/darktable/darktable.spec"
expect_refusal 'uncommitted changes'
grep -q 'local edit' "$tmp/w/darktable/darktable.spec" || { echo 'FAIL: edit lost'; fail=1; }

git -C "$tmp/w/darktable" commit -q -am 'local commit'
expect_refusal 'not in patches/'
[ "$(git -C "$tmp/w/darktable" log -1 --format=%s)" = 'local commit' ] || { echo 'FAIL: commit lost'; fail=1; }

# The SRPM that build leaves in the clone is not local work.
touch "$tmp/w/darktable/darktable-1-1.src.rpm"
if out=$("$tmp/w/bump.sh" export 2>&1); then echo "ok: export ignores a leftover SRPM"
else echo "FAIL: export with a leftover SRPM: $out"; fail=1; fi
exit $fail
