#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
staging=$(mktemp -d)
trap 'rm -rf -- "$staging"' EXIT
app="$staging/opt/jellyfin-vr"
mkdir -p "$app" "$staging/DEBIAN" "$staging/usr/share/applications" "$staging/usr/share/icons/hicolor/scalable/apps"
cp -R dist/linux/. "$app/"
find "$app" -type d -exec chmod 755 {} +
find "$app" -type f -exec chmod 644 {} +
chmod 755 "$app/JellyfinVR.x86_64"
find "$app/libexec" -type f -exec chmod 755 {} +
install -m644 mark.svg "$staging/usr/share/icons/hicolor/scalable/apps/jellyfin-vr.svg"
cat > "$staging/DEBIAN/control" <<'CONTROL'
Package: jellyfin-vr
Version: 0.2.0
Architecture: amd64
Section: video
Priority: optional
Maintainer: Jellyfin VR <35708120+JakeGreen2145@users.noreply.github.com>
Depends: libc6 (>= 2.35), libstdc++6, libvulkan1, libxkbcommon-x11-0, libx11-6, libasound2 | libasound2t64
Description: Independent native Jellyfin client for OpenXR headsets
 Browse and play Jellyfin media in an OpenXR theater or a desktop window.
CONTROL
cat > "$staging/usr/share/applications/jellyfin-vr.desktop" <<'DESKTOP'
[Desktop Entry]
Type=Application
Name=Jellyfin VR
Exec=/opt/jellyfin-vr/JellyfinVR.x86_64
Path=/opt/jellyfin-vr
Icon=jellyfin-vr
Terminal=false
Categories=AudioVideo;Player;
Actions=Desktop;

[Desktop Action Desktop]
Name=Open without VR
Exec=/opt/jellyfin-vr/JellyfinVR.x86_64 --xr-mode off
DESKTOP
chmod 755 "$staging" "$staging/DEBIAN"
dpkg-deb --root-owner-group -Zxz -z3 --build "$staging" dist/JellyfinVR-amd64.deb
