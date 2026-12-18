#!/bin/zsh
# Writes build/appcast.xml, the Sparkle update feed for build/Spruce-<version>.dmg (made by build-dmg.sh).
#   ./scripts/make-appcast.sh [download-url-prefix]
# The prefix defaults to this version's GitHub release: https://github.com/sindujan/Spruce/releases/download/v<version>/
#
# Signing key (the EdDSA private key whose public half is SUPublicEDKey in Resources/Info.plist):
#   SPARKLE_ED_PRIVATE_KEY   the key itself, e.g. from a GitHub Actions secret; never printed
#   otherwise                the key in your login Keychain, account SPARKLE_KEY_ACCOUNT (default "spruce")
#
# Both the DMG and the feed are signed, and the result is checked against the public key inside the built app,
# so a feed that Spruce would reject is never published.
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/toolchain.sh >/dev/null

VERSION=$(tr -d '[:space:]' < VERSION)
SHORT_VERSION=${VERSION%%-*}
APP=build/Spruce.app
DMG=build/Spruce-$VERSION.dmg
OUT=build/appcast.xml
PREFIX=${1:-https://github.com/sindujan/Spruce/releases/download/v$VERSION/}
[[ "$PREFIX" == */ ]] || PREFIX="$PREFIX/"
SPARKLE_BIN=.build/artifacts/sparkle/Sparkle/bin

[[ -x "$SPARKLE_BIN/sign_update" ]] || { echo "✗ $SPARKLE_BIN/sign_update not found: run scripts/build-app.sh first" >&2; exit 1; }
[[ -f "$DMG" ]] || { echo "✗ $DMG not found: run scripts/build-dmg.sh first" >&2; exit 1; }

plist() { /usr/libexec/PlistBuddy -c "Print :$1" "$APP/Contents/Info.plist"; }
BUILD=$(plist CFBundleVersion)
BUNDLE_ID=$(plist CFBundleIdentifier)
MIN_OS=$(plist LSMinimumSystemVersion)
[[ "$(plist CFBundleShortVersionString)" == "$SHORT_VERSION" ]] || { echo "✗ $APP is not version $SHORT_VERSION" >&2; exit 1; }
plist SUPublicEDKey >/dev/null 2>&1 || { echo "✗ $APP has no SUPublicEDKey" >&2; exit 1; }

sign() {
  if [[ -n "${SPARKLE_ED_PRIVATE_KEY:-}" ]]; then
    printf '%s\n' "$SPARKLE_ED_PRIVATE_KEY" | "$SPARKLE_BIN/sign_update" --ed-key-file - "$@"
  else
    "$SPARKLE_BIN/sign_update" --account "${SPARKLE_KEY_ACCOUNT:-spruce}" "$@"
  fi
}

echo "→ Signing $DMG"
if ! SIG_ATTRS=$(sign "$DMG"); then
  if [[ -n "${SPARKLE_ED_PRIVATE_KEY:-}" ]]; then
    # sign_update's own message can repeat the key, so don't show it.
    echo "✗ sign_update couldn't use SPARKLE_ED_PRIVATE_KEY (it expects the one-line key exported with generate_keys -x)" >&2
  else
    print -r -- "$SIG_ATTRS" >&2
  fi
  exit 1
fi
[[ "$SIG_ATTRS" =~ '^sparkle:edSignature="[A-Za-z0-9+/=]+" length="[0-9]+"$' ]] || { echo "✗ unexpected sign_update output" >&2; exit 1; }

NOTES=$(./scripts/changelog-section.sh "$VERSION")
[[ -n "$NOTES" ]] || { echo "✗ CHANGELOG.md has no notes for $VERSION" >&2; exit 1; }
[[ "$NOTES" != *"]]>"* ]] || { echo "✗ the $VERSION notes contain ]]>, which would break the feed" >&2; exit 1; }
PUBDATE=$(LC_ALL=C date -u '+%a, %d %b %Y %H:%M:%S +0000')

echo "→ Writing $OUT (build $BUILD)"
cat > "$OUT" <<XML
<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
  <channel>
    <title>Spruce</title>
    <link>https://github.com/sindujan/Spruce</link>
    <sparkle:bundleIdentifier>$BUNDLE_ID</sparkle:bundleIdentifier>
    <item>
      <title>Spruce $VERSION</title>
      <link>https://github.com/sindujan/Spruce/releases/tag/v$VERSION</link>
      <pubDate>$PUBDATE</pubDate>
      <sparkle:version>$BUILD</sparkle:version>
      <sparkle:shortVersionString>$VERSION</sparkle:shortVersionString>
      <sparkle:minimumSystemVersion>$MIN_OS</sparkle:minimumSystemVersion>
      <sparkle:fullReleaseNotesLink>https://github.com/sindujan/Spruce/blob/main/CHANGELOG.md</sparkle:fullReleaseNotesLink>
      <description sparkle:format="markdown"><![CDATA[
$NOTES
]]></description>
      <enclosure url="${PREFIX}Spruce-$VERSION.dmg" $SIG_ATTRS type="application/octet-stream" />
    </item>
  </channel>
</rss>
XML
xmllint --noout "$OUT"

echo "→ Signing the feed"
sign "$OUT" >/dev/null || { echo "✗ couldn't sign $OUT" >&2; exit 1; }

echo "→ Checking against the app's public key"
swift scripts/check-update.swift "$APP" "$DMG" "$OUT"
echo "✓ $OUT"
