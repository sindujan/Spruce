#!/bin/zsh
# Builds build/Spruce.app: a universal (Apple silicon + Intel) release build, ad-hoc signed.
# Works with full Xcode or with only the Xcode Command Line Tools.
#
# Environment:
#   ARCHS="arm64 x86_64"   architectures to build (default: both)
#   BUILD_NUMBER=<n>       CFBundleVersion (default: number of commits, so it always increases)
#   SIGN_IDENTITY="-"      codesign identity; "-" is ad-hoc. Set to a "Developer ID Application: …" identity to sign for notarization.
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/toolchain.sh

ARCHS=(${=ARCHS:-arm64 x86_64})
ARCH_FLAGS=()
for a in $ARCHS; do ARCH_FLAGS+=(--arch $a); done

echo "→ Building release binary (${ARCHS[*]})"
swift build -c release --product Spruce $ARCH_FLAGS
BIN_DIR="$(swift build -c release $ARCH_FLAGS --show-bin-path)"
BIN="$BIN_DIR/Spruce"
echo "  architectures: $(lipo -archs "$BIN")"
# Spruce loads Sparkle.framework from Contents/Frameworks through this runpath (set in Package.swift).
[[ "$(otool -l "$BIN")" == *"path @executable_path/../Frameworks "* ]] || { echo "✗ $BIN has no @executable_path/../Frameworks runpath" >&2; exit 1; }

echo "→ Making icon"
ICONSET=build/AppIcon.iconset
rm -rf "$ICONSET" && mkdir -p "$ICONSET"
[[ -f Resources/icon_1024.png ]] || swift scripts/make-icon.swift Resources/icon_1024.png
for s in 16 32 128 256 512; do
  sips -z $s $s Resources/icon_1024.png --out "$ICONSET/icon_${s}x${s}.png" >/dev/null
  sips -z $((s*2)) $((s*2)) Resources/icon_1024.png --out "$ICONSET/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o build/AppIcon.icns

echo "→ Assembling bundle"
APP=build/Spruce.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/Spruce"
# SwiftPM also records absolute toolchain folders as runpaths. dyld would look for Sparkle.framework there before
# Contents/Frameworks, so a framework planted in such a folder on a user's Mac could be loaded instead. Keep only
# /usr/lib/swift and @-relative runpaths.
EXE="$APP/Contents/MacOS/Spruce"
for p in ${(u)${(f)"$(otool -l "$EXE" | awk '$1 == "cmd" && $2 == "LC_RPATH" { getline; getline; print $2 }')"}}; do
  [[ "$p" == @* || "$p" == /usr/lib/swift ]] || install_name_tool -delete_rpath "$p" "$EXE"
done
RPATHS=$(otool -l "$EXE" | awk '$1 == "cmd" && $2 == "LC_RPATH" { getline; getline; print $2 }' | LC_ALL=C sort -u | tr '\n' ' ')
[[ "$RPATHS" == "/usr/lib/swift @executable_path/../Frameworks @loader_path " ]] || { echo "✗ unexpected runpaths: $RPATHS" >&2; exit 1; }
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp build/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
cp LICENSE "$APP/Contents/Resources/LICENSE.txt"
# Sparkle (software updates). ditto keeps the framework's symlinks and its own code signature.
mkdir -p "$APP/Contents/Frameworks"
ditto "$BIN_DIR/Sparkle.framework" "$APP/Contents/Frameworks/Sparkle.framework"
cp .build/artifacts/sparkle/Sparkle/LICENSE "$APP/Contents/Resources/Sparkle-LICENSE.txt"   # Sparkle's MIT notice

# The version lives in one place: the VERSION file (Semantic Versioning, e.g. 1.2.0 or 1.3.0-beta.1).
# macOS allows only digits and dots in CFBundleShortVersionString, so a pre-release suffix is dropped there.
VERSION=$(tr -d '[:space:]' < VERSION)
SHORT_VERSION=${VERSION%%-*}
BUILD_NUMBER=${BUILD_NUMBER:-$(git rev-list --count HEAD 2>/dev/null || echo 1)}
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $SHORT_VERSION" -c "Set :CFBundleVersion $BUILD_NUMBER" "$APP/Contents/Info.plist"
echo "→ Version $VERSION (build $BUILD_NUMBER)"

# Never --deep: Sparkle's helpers carry their own signatures and entitlements (Sparkle's documentation says so too).
SIGN_IDENTITY=${SIGN_IDENTITY:--}
if [[ "$SIGN_IDENTITY" == "-" ]]; then
  echo "→ Signing (ad-hoc)"
  # Sparkle.framework ships ad-hoc signed already; signing the app seals it in.
  codesign --force --sign - "$APP"
else
  echo "→ Signing with $SIGN_IDENTITY (hardened runtime)"
  # Inside out, as Sparkle documents: its helpers, then the framework, then the app.
  F="$APP/Contents/Frameworks/Sparkle.framework"
  sign() { codesign --force --options runtime --timestamp --sign "$SIGN_IDENTITY" "$@"; }
  sign "$F/Versions/B/XPCServices/Installer.xpc"
  sign --preserve-metadata=entitlements "$F/Versions/B/XPCServices/Downloader.xpc"
  sign "$F/Versions/B/Autoupdate"
  sign "$F/Versions/B/Updater.app"
  sign "$F"
  sign "$APP"
fi
codesign --verify --deep --strict "$APP"
echo "✓ $APP"
