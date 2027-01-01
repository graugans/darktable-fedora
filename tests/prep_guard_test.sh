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

# prep may stop later in this sandbox; only the surviving commits matter here.
clone=$tmp/w/darktable
run_prep() { DISTGIT=$tmp/distgit "$tmp/w/bump.sh" prep > "$tmp/out" 2>&1 || true; }
on_branch() { git -C "$clone" log --branches --format=%s | grep -qxF "$1"; }

git -C "$clone" switch -q -C update
echo more >> "$clone/darktable.spec"
git -C "$clone" commit -q -am 'second commit'
"$tmp/w/bump.sh" export > /dev/null
run_prep
if [ -z "$(git -C "$clone" branch --list 'backup/*')" ]; then echo "ok: no backup when nothing changed"
else echo "FAIL: needless backup branch"; fail=1; fi
if grep -q 'patches/ build version 1, but VERSION is' "$tmp/out"; then echo "ok: reports patches for another version"
else echo "FAIL: version mismatch not reported: $(cat "$tmp/out")"; fail=1; fi
git -C "$clone" commit -q --amend -m 'edited message'
git -C "$clone" switch -q --detach
git -C "$clone" branch -q -D rawhide
git -C "$clone" switch -q update
run_prep
if on_branch 'edited message'; then echo "ok: an edited commit message survives"
else echo "FAIL: edited message lost: $(cat "$tmp/out")"; fail=1; fi

git -C "$clone" switch -q -C update "$(cat "$tmp/w/patches/BASE")"
echo more >> "$clone/darktable.spec"
git -C "$clone" commit -q -am 'work on update'
git -C "$clone" switch -q -c other "$(cat "$tmp/w/patches/BASE")"
expect_refusal 'not in patches/'

echo 'Version: 2' > "$tmp/distgit/other"
git -C "$tmp/distgit" add . && git -C "$tmp/distgit" commit -q -m 'new base'
git -C "$tmp/distgit" rev-parse HEAD > "$tmp/w/patches/BASE"
git -C "$clone" switch -q update
expect_refusal 'not in patches/'
on_branch 'work on update' || { echo 'FAIL: commit lost after BASE moved'; fail=1; }
exit $fail
