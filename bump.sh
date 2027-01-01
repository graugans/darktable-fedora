#!/usr/bin/env bash
# Bump the Fedora darktable package to a new version.
#   ./bump.sh prep    clone, set version, fetch sources, test patches
#   ./bump.sh build   install build dependencies and build the RPMs
# Nothing is committed, pushed or uploaded.
set -euo pipefail

VERSION=${VERSION:-5.8.0}
# SHA256 of the GitHub release tarball (computed locally on 2026-12-30)
SHA256=${SHA256:-9d97cf3c3adf260efd71cc79cea9ac066c6d8395e967eba64ccf20a0e32731af}
DISTGIT=${DISTGIT:-https://src.fedoraproject.org/rpms/darktable.git}
BRANCH=${BRANCH:-rawhide}

ROOT=$(cd "$(dirname "$0")" && pwd)
PKG=$ROOT/darktable
LOGS=$ROOT/logs
SPEC=$PKG/darktable.spec
mkdir -p "$LOGS"

rpmb() {
    rpmbuild --define "_topdir $PKG/rpmbuild" --define "_sourcedir $PKG" \
             --define "_srcrpmdir $PKG" "$@"
}

add_br() {
    grep -qF "$1" "$SPEC" && return 0
    awk -v br="BuildRequires:  $1" \
        '!d && /^BuildRequires:/ { print br; d=1 } { print }' "$SPEC" > "$SPEC.new"
    cat "$SPEC.new" > "$SPEC"; rm "$SPEC.new"
    echo "  + $1"
}

prep() {
    [ -d "$PKG" ] || git clone -b "$BRANCH" "$DISTGIT" "$PKG"
    cd "$PKG"
    # keep rpmbuild output from showing up as a change in the repo
    grep -qx 'rpmbuild/' .git/info/exclude || echo 'rpmbuild/' >> .git/info/exclude

    local old; old=$(awk '/^Version:/ { print $2; exit }' "$SPEC")
    echo "== Version: $old -> $VERSION"
    sed -i -E "0,/^Version:/s/^(Version:[[:space:]]*).*/\1$VERSION/" "$SPEC"
    if ! grep -qE '^Release:.*%\{?\??autorelease' "$SPEC"; then
        echo "!! No %autorelease: adjust Release and %changelog by hand"
    fi

    echo "== New BuildRequires in 5.8 (Wayland HDR, OpenCV)"
    add_br 'pkgconfig(wayland-client) >= 1.20'
    add_br 'pkgconfig(wayland-scanner)'
    add_br 'opencv-devel'

    echo "== Sources"
    spectool -g -C "$PKG" "$SPEC"
    echo "$SHA256  darktable-$VERSION.tar.xz" | sha256sum -c -

    echo "== Patches"
    grep -nE '^Patch[0-9]*:' "$SPEC" || echo "  (no patches in the spec)"
    if rpmb -bp --nodeps "$SPEC" > "$LOGS/prep.log" 2>&1; then
        echo "OK: %prep succeeds"
    else
        echo "ERROR in %prep, see logs/prep.log:"
        grep -nE 'Patch #|FAILED|reject|error:|No such file' "$LOGS/prep.log" || tail -20 "$LOGS/prep.log"
        exit 1
    fi
}

build() {
    cd "$PKG"
    sudo dnf -y builddep "$SPEC"
    if rpmb -ba "$SPEC" 2>&1 | tee "$LOGS/build.log"; then
        find "$PKG/rpmbuild/RPMS" -name '*.rpm'
        rpmlint "$SPEC" "$PKG/rpmbuild/RPMS" | tee "$LOGS/rpmlint.log" || true
    else
        echo "ERROR in build, see logs/build.log"
        exit 1
    fi
}

case "${1:-}" in
    prep) prep ;;
    build) build ;;
    *) sed -n '2,5p' "$0"; exit 2 ;;
esac
