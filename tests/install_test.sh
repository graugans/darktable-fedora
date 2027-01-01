#!/usr/bin/env bash
# Usage: tests/install_test.sh <44|45|rawhide>
# Upgrade darktable from the Fedora repos to the RPMs in logs/<release>/, then
# install and exercise darktable-mcp. Finally install all packages from scratch.
# Uses its own mock chroot.
set -euo pipefail
case "${1:-}" in 44|45|rawhide) ;; *) sed -n '2s/^# //p' "$0"; exit 2 ;; esac

root=$(cd "$(dirname "$0")/.." && pwd)
rpms=$root/logs/$1
new=5.8.0
m() { mock -q -r "fedora-$1-x86_64" --uniqueext=install --isolation=simple --no-bootstrap-image "${@:2}"; }
in_chroot() { m "$release" --chroot -- "$1"; }
release=$1
die() { echo "FAIL: $*" >&2; exit 1; }

main_rpm=$(ls "$rpms"/darktable-"$new"-*.x86_64.rpm)
mcp_rpm=$(ls "$rpms"/darktable-mcp-"$new"-*.x86_64.rpm)

m "$release" --init
trap 'm "$release" --clean' EXIT
m "$release" --install darktable python3
old=$(in_chroot "rpm -q --qf '%{version}' darktable")
[ "$old" != "$new" ] || die "the repos already ship $new; the upgrade is not tested"

m "$release" --install "$main_rpm"
[ "$(in_chroot "rpm -q --qf '%{version}' darktable")" = "$new" ] || die "upgrade did not install $new"
in_chroot "! rpm -q darktable-mcp && test ! -e /usr/bin/darktable-mcp && test ! -e /usr/share/darktable/mcp_tools.json" \
    || die "the main package brings in MCP files"
echo "ok: upgrade $old -> $new without MCP"

m "$release" --install "$mcp_rpm"
in_chroot "rpm -V --nomtime darktable darktable-mcp" || die "installed files do not verify"
in_chroot "darktable-cli --version" | grep -F "$new" || die "darktable-cli does not report $new"
m "$release" --copyin "$root/tests/mcp_smoke.py" /tmp/mcp_smoke.py
in_chroot "python3 /tmp/mcp_smoke.py"

# Clean install of every package, in a chroot without darktable
m "$release" --clean
m "$release" --init
m "$release" --install "$main_rpm" "$mcp_rpm" \
    "$rpms"/darktable-tools-{basecurve,noise}-"$new"-*.x86_64.rpm
in_chroot "rpm -V --nomtime darktable darktable-mcp darktable-tools-basecurve darktable-tools-noise" \
    || die "clean install does not verify"
echo "ok: clean install of all packages"
echo "PASS: fedora-$release"
