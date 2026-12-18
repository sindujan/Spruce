#!/bin/zsh
# Creates a throwaway "home folder" full of fake junk for exercising Spruce's cleanup flows:
#   ./scripts/make-test-home.sh /path/to/testhome
#   open build/Spruce.app --args --home=/path/to/testhome
# Refuses to touch a folder that already exists, so it can never overwrite anything.
set -euo pipefail
H="${1:?usage: make-test-home.sh <new folder>}"
[[ -e "$H" ]] && { echo "Refusing: $H already exists" >&2; exit 1; }

f() { mkdir -p "$(dirname "$H/$1")"; head -c "$2" /dev/urandom > "$H/$1"; }

# System Junk
f "Library/Caches/com.sprucetest.cacheapp/blob.bin" 2000000
f "Library/Logs/SPRUCE-TEST.log" 500000
f "Library/Saved Application State/com.sprucetest.app.savedState/data.data" 10000
f ".npm/_cacache/SPRUCE-TEST-index" 1000000
f "Downloads/SPRUCE-TEST-installer.dmg" 3000000
# Trash
f ".Trash/SPRUCE-TEST-already-trashed.txt" 100000
# Uninstaller: a fake app plus its leftovers, and decoys that must NOT match
APP="$H/Applications/SpruceTest Fake.app"
mkdir -p "$APP/Contents/MacOS"
cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>local.sprucetest.fakeapp</string>
<key>CFBundleName</key><string>SpruceTest Fake</string>
<key>CFBundleExecutable</key><string>fake</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
</dict></plist>
PLIST
head -c 1000000 /dev/urandom > "$APP/Contents/MacOS/fake"
f "Library/Application Support/SpruceTest Fake/data.db" 1000000
f "Library/Preferences/local.sprucetest.fakeapp.plist" 2000
f "Library/Caches/local.sprucetest.fakeapp/cache.bin" 1000000
f "Library/Containers/local.sprucetest.fakeapp/Data/x" 500000
f "Library/Application Support/SpruceTest Fake Pro/DECOY-keep.db" 300000
f "Library/Preferences/local.sprucetest.fakeappother.plist" 2000
# Orphan leftovers of an app that is not installed
f "Library/Containers/com.sprucetestvendor.removedapp/Data/old.bin" 2000000
# Large & Old Files (allocated > 50 MB)
f "Movies/SPRUCE-TEST-big.mov" 60000000
# Duplicates
f "Documents/dupA/SPRUCE-TEST-photo.jpg" 300000
mkdir -p "$H/Documents/dupB" && cp "$H/Documents/dupA/SPRUCE-TEST-photo.jpg" "$H/Documents/dupB/SPRUCE-TEST-photo copy.jpg"
# Privacy (fake Chrome profile)
f "Library/Application Support/Google/Chrome/Default/History" 200000
f "Library/Application Support/Google/Chrome/Default/Cookies" 50000
f "Library/Caches/Google/Chrome/SPRUCE-TEST-cache/data" 400000
# Malware Check: a launch agent pointing at a hidden temp program that doesn't exist
mkdir -p "$H/Library/LaunchAgents"
for n in agent agent2; do
cat > "$H/Library/LaunchAgents/com.sprucetest.$n.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>Label</key><string>com.sprucetest.$n</string>
<key>ProgramArguments</key><array><string>/private/tmp/.sprucetest/$n</string></array>
</dict></plist>
PLIST
done
echo "✓ Test home ready: $H"
