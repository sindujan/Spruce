#!/bin/zsh
# Builds build/Spruce-<version>.dmg (app + Applications shortcut, volume icon, file icon)
# and build/Spruce-<version>.dmg.sha256 for the release page.
set -euo pipefail
cd "$(dirname "$0")/.."

# hdiutil sometimes fails with "Resource busy" (e.g. while the disk image is being scanned): retry it.
retry() {
  local n=1
  until "$@"; do
    (( n >= 5 )) && return 1
    echo "  retrying ($n): $*"; sleep $(( n * 5 )); (( n++ ))
  done
}

[[ "${SKIP_APP_BUILD:-0}" == 1 ]] || ./scripts/build-app.sh

APP=build/Spruce.app
VERSION=$(tr -d '[:space:]' < VERSION)
DMG=build/Spruce-$VERSION.dmg
STAGE=build/dmg-stage
SETFILE=$(xcrun -f SetFile 2>/dev/null || echo /Library/Developer/CommandLineTools/usr/bin/SetFile)

echo "→ Staging"
rm -rf "$STAGE" "$DMG" build/Spruce-rw.dmg
mkdir -p "$STAGE"
cp -R "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Applications"

echo "→ Creating disk image"
retry hdiutil create -quiet -volname "Spruce for Mac" -srcfolder "$STAGE" -fs HFS+ -format UDRW -ov build/Spruce-rw.dmg

echo "→ Setting volume icon"
MOUNT=$(retry hdiutil attach -nobrowse -noverify -noautoopen build/Spruce-rw.dmg | awk -F'\t' '/\/Volumes\// {print $NF}')
cp build/AppIcon.icns "$MOUNT/.VolumeIcon.icns"
"$SETFILE" -c icnC "$MOUNT/.VolumeIcon.icns"
"$SETFILE" -a C "$MOUNT"
sync
retry hdiutil detach -quiet "$MOUNT" || hdiutil detach -force "$MOUNT"

echo "→ Compressing"
retry hdiutil convert -quiet build/Spruce-rw.dmg -format UDZO -imagekey zlib-level=9 -o "$DMG"
rm -f build/Spruce-rw.dmg
rm -rf "$STAGE"

echo "→ Setting the .dmg file icon (cosmetic; skipped if no window server)"
osascript -l JavaScript -e "
  ObjC.import('AppKit');
  const img = \$.NSImage.alloc.initWithContentsOfFile('$PWD/build/AppIcon.icns');
  \$.NSWorkspace.sharedWorkspace.setIconForFileOptions(img, '$PWD/$DMG', 0);
" >/dev/null || true

echo "→ Checksum"
(cd build && shasum -a 256 "$(basename "$DMG")" > "$(basename "$DMG").sha256" && cat "$(basename "$DMG").sha256")

echo "✓ $DMG ($(du -h "$DMG" | cut -f1))"
