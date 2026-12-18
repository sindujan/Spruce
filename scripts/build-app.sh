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
BIN="$(swift build -c release $ARCH_FLAGS --show-bin-path)/Spruce"
echo "  architectures: $(lipo -archs "$BIN")"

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
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp build/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
cp LICENSE "$APP/Contents/Resources/LICENSE.txt"

# The version lives in one place: the VERSION file (Semantic Versioning, e.g. 1.2.0 or 1.3.0-beta.1).
# macOS allows only digits and dots in CFBundleShortVersionString, so a pre-release suffix is dropped there.
VERSION=$(tr -d '[:space:]' < VERSION)
SHORT_VERSION=${VERSION%%-*}
BUILD_NUMBER=${BUILD_NUMBER:-$(git rev-list --count HEAD 2>/dev/null || echo 1)}
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $SHORT_VERSION" -c "Set :CFBundleVersion $BUILD_NUMBER" "$APP/Contents/Info.plist"
echo "→ Version $VERSION (build $BUILD_NUMBER)"

SIGN_IDENTITY=${SIGN_IDENTITY:--}
if [[ "$SIGN_IDENTITY" == "-" ]]; then
  echo "→ Signing (ad-hoc)"
  codesign --force --deep --sign - "$APP"
else
  echo "→ Signing with $SIGN_IDENTITY (hardened runtime)"
  codesign --force --deep --options runtime --timestamp --sign "$SIGN_IDENTITY" "$APP"
fi
echo "✓ $APP"
