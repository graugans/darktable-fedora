#!/usr/bin/env bash
# Usage:
#   ./bump.sh prep                     clone dist-git, apply patches/, fetch sources, run %prep
#   ./bump.sh build <44|45|rawhide>    build RPMs in a clean mock chroot, results in logs/<release>/
#   ./bump.sh export                   write the commits in darktable/ back to patches/
# Nothing is pushed or uploaded.
set -euo pipefail

# Renovate proposes new releases here. SHA256 and patches/ must be updated by hand.
# renovate: datasource=github-releases depName=darktable-org/darktable
VERSION=5.8.0
# SHA256 of the GitHub release tarball for VERSION (computed locally)
SHA256=${SHA256:-9d97cf3c3adf260efd71cc79cea9ac066c6d8395e967eba64ccf20a0e32731af}
DISTGIT=${DISTGIT:-https://src.fedoraproject.org/rpms/darktable.git}

ROOT=$(cd "$(dirname "$0")" && pwd)
PKG=$ROOT/darktable
LOGS=$ROOT/logs
SPEC=$PKG/darktable.spec
PATCHES=$ROOT/patches
MOCK_FLAGS=(--isolation=simple --no-bootstrap-image)

usage() { sed -n '2,6s/^# \{0,1\}//p' "$0"; exit 2; }
die() { echo "ERROR: $*" >&2; exit 1; }
base() { cat "$PATCHES/BASE"; }
patch_ids() { git patch-id --stable | cut -d' ' -f1 | sort; }

# build leaves an SRPM in the clone; it is not local work.
local_changes() { git -C "$PKG" status --porcelain -- ':!*.src.rpm'; }

series() { git -C "$PKG" format-patch --stdout --zero-commit --no-signature "$(base)..$1"; }

# Refuse to throw away work that exists only in the clone.
check_clone() {
    [ -z "$(local_changes)" ] || die "darktable/ has uncommitted changes"
    git -C "$PKG" cat-file -e "$(base)^{commit}" 2>/dev/null || git -C "$PKG" fetch -q origin
    git -C "$PKG" cat-file -e "$(base)^{commit}" || die "the commit in patches/BASE is not in darktable/"

    local known refs=(HEAD) log extra
    known=$(find "$PATCHES" -name '*.patch' -exec cat {} + | patch_ids)
    if git -C "$PKG" show-ref -q --verify refs/heads/update; then refs+=(update); fi
    log=$(git -C "$PKG" log -p "${refs[@]}" --not "$(base)" --remotes)
    extra=$(comm -23 <(patch_ids <<< "$log" | uniq) <(echo "$known"))
    [ -z "$extra" ] || die "darktable/ has commits that are not in patches/ (run ./bump.sh export)"

    # Same changes, but for example an edited commit message: keep a copy.
    if [ "${#refs[@]}" -eq 2 ] && ! diff -qB <(series update) <(cat "$PATCHES"/*.patch) > /dev/null; then
        local backup; backup=backup/$(git -C "$PKG" rev-parse --short update)
        git -C "$PKG" branch -f "$backup" update
        echo "== Previous commits kept in darktable/ as branch $backup"
    fi
}

prep() {
    if [ -d "$PKG" ]; then check_clone; else git clone -b rawhide "$DISTGIT" "$PKG"; fi
    cd "$PKG"
    grep -qx 'rpmbuild/' .git/info/exclude || echo 'rpmbuild/' >> .git/info/exclude

    echo "== Patch series"
    git switch -q -C update "$(base)"
    git -c commit.gpgsign=false am "$PATCHES"/*.patch

    local patched; patched=$(awk '/^Version:/ { print $2; exit }' "$SPEC")
    [ "$patched" = "$VERSION" ] || die "patches/ build version $patched, but VERSION is $VERSION"

    echo "== Sources"
    spectool -g -C "$PKG" "$SPEC"
    echo "$SHA256  $(basename "$(spectool -l -s 0 "$SPEC" | awk '{ print $2 }')")" | sha256sum -c -

    echo "== %prep"
    mkdir -p "$LOGS"
    if rpmbuild -bp --nodeps --define "_topdir $PKG/rpmbuild" --define "_sourcedir $PKG" \
            "$SPEC" > "$LOGS/prep.log" 2>&1; then
        echo "OK: %prep succeeds"
    else
        tail -20 "$LOGS/prep.log"
        die "%prep failed, see logs/prep.log"
    fi
}

build() {
    local release=$1 branch=f$1 out=$LOGS/$1 srpm
    [ "$release" = rawhide ] && branch=rawhide
    [ -f "$SPEC" ] || die "run ./bump.sh prep first"
    cd "$PKG"
    rm -f "$PKG"/*.src.rpm
    fedpkg --release "$branch" srpm
    srpm=$(ls "$PKG"/*.src.rpm)
    mkdir -p "$out"
    rm -f "$out"/*.rpm
    mock -r "fedora-$release-x86_64" "${MOCK_FLAGS[@]}" --resultdir "$out" --rebuild "$srpm"
    ls "$out"/*.rpm
}

export_series() {
    [ -z "$(local_changes)" ] || die "commit your changes in darktable/ first"
    rm -f "$PATCHES"/*.patch
    git -C "$PKG" format-patch -q --zero-commit --no-signature -o "$PATCHES" "$(base)"
    ls "$PATCHES"/*.patch
}

case "$*" in
    prep) prep ;;
    'build 44'|'build 45'|'build rawhide') build "$2" ;;
    export) export_series ;;
    *) usage ;;
esac
