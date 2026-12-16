#!/usr/bin/env bash
# Builds dist/routepilot_<version>_<arch>.deb: a self-contained app in /opt/routepilot
# that does not depend on this checkout. Needs uv and dpkg-deb.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
version="$(sed -n 's/^__version__ = "\(.*\)"/\1/p' "$root/src/routepilot/__init__.py")"
arch="$(dpkg --print-architecture)"
py="$(/usr/bin/python3 -c 'import sys; print("%d.%d" % sys.version_info[:2])')"
next="${py%.*}.$((${py#*.} + 1))"
stage="$(mktemp -d)"
trap 'rm -rf "$stage"' EXIT
chmod 755 "$stage"

uv venv --quiet --relocatable --python /usr/bin/python3 "$stage/opt/routepilot"
uv pip install --quiet --link-mode=copy --compile-bytecode --python "$stage/opt/routepilot/bin/python" "$root"

mkdir -p "$stage/usr/bin" "$stage/DEBIAN"
for cmd in routepilot routepilot-gui routepilot-apply routepilot-recover; do
    ln -s "/opt/routepilot/bin/$cmd" "$stage/usr/bin/$cmd"
done
install -Dm644 "$root/src/routepilot/ui/resources/routepilot.svg" \
    "$stage/usr/share/icons/hicolor/scalable/apps/routepilot.svg"
mkdir -p "$stage/usr/share/applications"
sed -e 's|^Exec=routepilot-|Exec=/usr/bin/routepilot-|' "$root/packaging/desktop/routepilot.desktop" \
    >"$stage/usr/share/applications/routepilot.desktop"

cat >"$stage/DEBIAN/control" <<CONTROL
Package: routepilot
Version: $version
Architecture: $arch
Maintainer: pedramkhademi619
Depends: python3 (>= $py), python3 (<< $next), nftables, pkexec
Section: net
Priority: optional
Description: Split tunneling for Linux desktops
 Send chosen domains and IP ranges around (or through) your VPN.
CONTROL

chmod -R go-w "$stage"
mkdir -p "$root/dist"
deb="$root/dist/routepilot_${version}_${arch}.deb"
dpkg-deb --build --root-owner-group "$stage" "$deb" >/dev/null
echo "$deb"
