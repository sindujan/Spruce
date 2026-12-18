#!/bin/zsh
# Builds build/Spruce-<version>.dmg (a drag-to-Applications window with the Spruce icon in its header,
# Uninstall Spruce, volume icon, file icon) and build/Spruce-<version>.dmg.sha256 for the release page.
#
# Environment:
#   SKIP_APP_BUILD=1     reuse build/Spruce.app
#   SIGN_IDENTITY="-"    codesign identity, as in build-app.sh ("-" is ad-hoc)
set -euo pipefail
cd "$(dirname "$0")/.."

# hdiutil sometimes fails with "Resource busy" (e.g. while the disk image is being scanned): retry it.
retry() {
  local n=1
  until "$@" 2> >(grep -v "is deprecated" >&2); do
    (( n >= 5 )) && return 1
    echo "  retrying ($n): $*"; sleep $(( n * 5 )); (( n++ ))
  done
}

# Runs a command silently; prints its output only if it fails.
quiet() {
  local out
  if ! out=$("$@" 2>&1); then print -r -- "$out" >&2; return 1; fi
}

SIGN_IDENTITY=${SIGN_IDENTITY:--}
export SIGN_IDENTITY
[[ "${SKIP_APP_BUILD:-0}" == 1 ]] || ./scripts/build-app.sh

APP=build/Spruce.app
VERSION=$(tr -d '[:space:]' < VERSION)
VOLNAME="Spruce for Mac"
DMG=build/Spruce-$VERSION.dmg
WORK=build/dmg-work
STAGE=$WORK/stage
SETFILE=$(xcrun -f SetFile 2>/dev/null || echo /Library/Developer/CommandLineTools/usr/bin/SetFile)

echo "→ Staging"
rm -rf "$WORK" "$DMG" "$DMG.sha256"
mkdir -p "$STAGE/.background"
cp -R "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Applications"

echo "→ Building Uninstall Spruce"
UNINSTALLER="$STAGE/Uninstall Spruce.app"
quiet osacompile -o "$UNINSTALLER" Installer/Uninstall.applescript
quiet swift scripts/make-icon.swift "$WORK/uninstall.png" uninstall
ICONSET="$WORK/Uninstall.iconset" && mkdir -p "$ICONSET"
for s in 16 32 128 256 512; do
  sips -z $s $s "$WORK/uninstall.png" --out "$ICONSET/icon_${s}x${s}.png" >/dev/null
  sips -z $((s*2)) $((s*2)) "$WORK/uninstall.png" --out "$ICONSET/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$UNINSTALLER/Contents/Resources/applet.icns"
rm -f "$UNINSTALLER/Contents/Resources/Assets.car"   # let applet.icns win over the default script icon
plutil -replace CFBundleIdentifier -string "com.studiosinx.Spruce.Uninstaller" "$UNINSTALLER/Contents/Info.plist"
plutil -replace CFBundleName -string "Uninstall Spruce" "$UNINSTALLER/Contents/Info.plist"
plutil -replace NSHumanReadableCopyright -string "Copyright © 2026 Studio SinX. MIT License." "$UNINSTALLER/Contents/Info.plist"
if [[ "$SIGN_IDENTITY" == "-" ]]; then
  quiet codesign --force --deep --sign - "$UNINSTALLER"
else
  quiet codesign --force --deep --options runtime --timestamp --sign "$SIGN_IDENTITY" "$UNINSTALLER"
fi

echo "→ Drawing the window background"
quiet swift scripts/make-dmg-background.swift "$WORK/bg.png" 1 Resources/icon_1024.png
quiet swift scripts/make-dmg-background.swift "$WORK/bg@2x.png" 2 Resources/icon_1024.png
quiet tiffutil -cathidpicheck "$WORK/bg.png" "$WORK/bg@2x.png" -out "$STAGE/.background/background.tiff"

echo "→ Creating disk image"
# Eject an earlier copy that's still open, so Finder lays out the new one.
for v in "/Volumes/$VOLNAME"*(N); do hdiutil detach -quiet "$v" 2>/dev/null || hdiutil detach -force "$v" 2>/dev/null || true; done
retry hdiutil create -quiet -volname "$VOLNAME" -srcfolder "$STAGE" -fs HFS+ -format UDRW -ov "$WORK/rw.dmg"
MOUNT=$(retry hdiutil attach -noverify -noautoopen "$WORK/rw.dmg" | awk -F'\t' '/\/Volumes\// {print $NF}')

echo "→ Laying out the Finder window"
layout() {
  osascript 2>&1 <<EOF
with timeout of 30 seconds
tell application "Finder"
  tell disk "$(basename "$MOUNT")"
    open
    set current view of container window to icon view
    set toolbar visible of container window to false
    set statusbar visible of container window to false
    set the bounds of container window to {200, 120, 860, 612}
    set opts to the icon view options of container window
    set arrangement of opts to not arranged
    set icon size of opts to 100
    set text size of opts to 13
    set background picture of opts to file ".background:background.tiff"
    set position of item "Spruce.app" of container window to {170, 180}
    set position of item "Applications" of container window to {490, 180}
    set position of item "Uninstall Spruce.app" of container window to {330, 355}
    close
    open
    update without registering applications
    delay 2
    close
  end tell
end tell
end timeout
EOF
}
# Finder can take a few seconds to see a newly attached disk, so try a few times.
LAID_OUT=0
for attempt in 1 2 3 4; do
  if LAYOUT_OUT=$(layout); then LAID_OUT=1; break; fi
  sleep 3
done
[[ -f "$MOUNT/.DS_Store" ]] || LAID_OUT=0
if (( ! LAID_OUT )); then
  echo "  ⚠︎ skipped the custom window: ${LAYOUT_OUT:-Finder saved no layout}"
  if [[ -n "${GITHUB_ACTIONS:-}" ]]; then
    echo "::warning::The DMG has no custom installer window (Finder layout failed): ${LAYOUT_OUT:-no .DS_Store}"
  fi
  echo "    (if it says Finder isn't allowed, let this app control Finder in Privacy & Security → Automation)"
fi

echo "→ Setting volume icon"
# Added after the Finder step, which deletes it while saving the layout.
cp build/AppIcon.icns "$MOUNT/.VolumeIcon.icns"
"$SETFILE" -c icnC "$MOUNT/.VolumeIcon.icns"
"$SETFILE" -a V "$MOUNT/.VolumeIcon.icns"
"$SETFILE" -a C "$MOUNT"

echo "→ Checking signatures"
xattr -cr "$MOUNT/Spruce.app" "$MOUNT/Uninstall Spruce.app"
codesign --verify --deep --strict "$MOUNT/Spruce.app"
codesign --verify --deep --strict "$MOUNT/Uninstall Spruce.app"
sync
# Give Finder up to 15 s to let go of the disk before forcing it.
for i in {1..15}; do hdiutil detach -quiet "$MOUNT" 2>/dev/null && break; sleep 1; done
[[ -d "$MOUNT" ]] && hdiutil detach -force "$MOUNT" 2>/dev/null

echo "→ Compressing"
retry hdiutil convert -quiet "$WORK/rw.dmg" -format UDZO -imagekey zlib-level=9 -o "$DMG"
rm -rf "$WORK"

if [[ "$SIGN_IDENTITY" != "-" ]]; then
  echo "→ Signing the disk image"
  codesign --force --timestamp --sign "$SIGN_IDENTITY" "$DMG"
fi

echo "→ Setting the .dmg file icon (cosmetic; skipped if no window server)"
osascript -l JavaScript -e "
  ObjC.import('AppKit');
  const img = \$.NSImage.alloc.initWithContentsOfFile('$PWD/build/AppIcon.icns');
  \$.NSWorkspace.sharedWorkspace.setIconForFileOptions(img, '$PWD/$DMG', 0);
" >/dev/null 2>&1 || true

echo "→ Checksum"
(cd build && shasum -a 256 "$(basename "$DMG")" > "$(basename "$DMG").sha256" && cat "$(basename "$DMG").sha256")

echo "✓ $DMG ($(du -h "$DMG" | cut -f1 | tr -d ' '))"
