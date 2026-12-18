#!/bin/zsh
# Writes the release page text for a version to stdout: the app icon and a one-line description (so people can
# see what they're downloading), that version's section of CHANGELOG.md, then install steps and the checksum.
#   ./scripts/release-notes.sh 1.1.1 > build/notes.md
# Needs build/Spruce-<version>.dmg.sha256 (from build-dmg.sh).
set -euo pipefail
cd "$(dirname "$0")/.."
VERSION=${1:-$(tr -d '[:space:]' < VERSION)}
REPO=${REPO:-sindujan/Spruce}
SUM=build/Spruce-$VERSION.dmg.sha256
[[ -f $SUM ]] || { echo "✗ $SUM not found: run ./scripts/build-dmg.sh first" >&2; exit 1; }
CHANGES=$(./scripts/changelog-section.sh "$VERSION")
[[ "$CHANGES" == *[^[:space:]]* ]] || { echo "✗ No section for $VERSION in CHANGELOG.md" >&2; exit 1; }

# The icon comes from this version's tag, so an old release page keeps showing the icon it shipped with.
cat <<HEADER
<p align="center"><img src="https://raw.githubusercontent.com/$REPO/v$VERSION/Resources/icon_1024.png" width="128" height="128" alt="Spruce app icon: a stethoscope on a green background"></p>
<p align="center"><b>Spruce $VERSION</b> gives your Mac a checkup: it finds junk, leftovers and large files, shows you everything first, and moves only what you choose to the Trash.<br>Free and open source, for macOS 14 or later. Made by Sindujan De Silva, Studio SinX.</p>

HEADER
print -r -- "$CHANGES"
cat <<FOOTER

### Install
Already on 1.1.0 or later? Choose **Spruce → Check for Updates…**.

New install, or on 1.0.x: download **Spruce-$VERSION.dmg**, open it and drag Spruce to Applications. Spruce isn't notarized yet, so the first time you open it macOS will block it. See [Installing Spruce](https://github.com/$REPO/blob/main/docs/INSTALL.md) for the one-time steps.

SHA-256: \`$(cut -d' ' -f1 "$SUM")\`
FOOTER
