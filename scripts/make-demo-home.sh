#!/bin/zsh
# Creates a "home folder" of made-up files for README screenshots: plausible names, nothing real.
#   ./scripts/make-demo-home.sh /path/to/demohome
#   open build/Spruce.app --args --home=/path/to/demohome --screenshot --module=smartCare --scan
# Like make-test-home.sh, it refuses to touch a folder that already exists. It needs about 1 GB of disk.
set -euo pipefail
H="${1:?usage: make-demo-home.sh <new folder>}"
[[ -e "$H" ]] && { echo "Refusing: $H already exists" >&2; exit 1; }

# f <path> <MB> [days old]
f() {
  mkdir -p "$(dirname "$H/$1")"
  head -c $(( $2 * 1000000 )) /dev/urandom > "$H/$1"
  [[ -n "${3:-}" ]] && touch -t "$(date -v-${3}d +%Y%m%d%H%M)" "$H/$1"
  true
}

# System Junk
f "Library/Caches/com.example.photostudio/previews.db" 120
f "Library/Caches/com.example.musicplayer/artwork.cache" 80
f "Library/Caches/com.example.browser/Cache/data_1" 45
f "Library/Developer/Xcode/DerivedData/DemoApp-abcdefgh/Build/Intermediates.noindex/obj.o" 150
f "Library/Logs/DemoApp/DemoApp-2026-11.log" 12
f "Library/Saved Application State/com.example.notes.savedState/windows.plist" 1
f ".npm/_cacache/content-v2/sha512/aa/blob" 60
f "Downloads/OldEditor-2.4.dmg" 90 120
f "Downloads/Setup-Helper.pkg" 25 75

# Trash
f ".Trash/Old Presentation.key" 40
f ".Trash/Screenshot 2026-11-02 at 10.14.png" 5

# Uninstaller: an installed demo app with leftovers
APP="$H/Applications/Notely.app"
mkdir -p "$APP/Contents/MacOS"
cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>com.example.notely</string>
<key>CFBundleName</key><string>Notely</string>
<key>CFBundleExecutable</key><string>Notely</string>
<key>CFBundleShortVersionString</key><string>3.2</string>
</dict></plist>
PLIST
head -c 18000000 /dev/urandom > "$APP/Contents/MacOS/Notely"
f "Library/Application Support/Notely/library.sqlite" 30
f "Library/Caches/com.example.notely/thumbnails.bin" 15
f "Library/Preferences/com.example.notely.plist" 1
f "Library/Containers/com.example.notely/Data/Library/state.bin" 8

# Leftovers of an app that's no longer installed (another vendor: Spruce won't flag com.example.* data
# while a com.example app is installed, since it may be shared)
f "Library/Containers/com.pixelforge.retroquest/Data/Library/saves.bin" 95
f "Library/Application Support/com.pixelforge.retroquest/assets.pak" 60

# Large & Old Files (over 50 MB)
f "Movies/Holiday Video 2025.mov" 220 200
f "Downloads/Archive-backup.zip" 120 400

# Duplicates
f "Pictures/Beach.jpg" 3
mkdir -p "$H/Pictures/Exports" && cp -p "$H/Pictures/Beach.jpg" "$H/Pictures/Exports/Beach copy.jpg"
f "Documents/Quarterly Report.pdf" 2
cp -p "$H/Documents/Quarterly Report.pdf" "$H/Downloads/Quarterly Report (1).pdf"

# An empty Safari folder, so the demo home reads as having Full Disk Access (no banner in screenshots)
mkdir -p "$H/Library/Safari"

# Privacy (a demo Chrome profile)
f "Library/Application Support/Google/Chrome/Default/History" 1
f "Library/Application Support/Google/Chrome/Default/Cookies" 1
f "Library/Caches/Google/Chrome/Default/Cache/data_0" 35

# Malware Check: a launch agent running a hidden program from a temp folder
mkdir -p "$H/Library/LaunchAgents"
cat > "$H/Library/LaunchAgents/com.example.update-helper.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>Label</key><string>com.example.update-helper</string>
<key>ProgramArguments</key><array><string>/private/tmp/.update-helper/helper</string></array>
<key>RunAtLoad</key><true/>
</dict></plist>
PLIST

# Sample cleanup history, so the Dashboard's "Cleaned so far" chart has something to show
d() { date -u -v-${1}d +%Y-%m-%dT%H:%M:%SZ; }
mkdir -p "$H/Library/Application Support/Spruce"
cat > "$H/Library/Application Support/Spruce/activity.json" <<JSON
{
  "cleanups" : [
    { "area" : "System Junk", "bytes" : 1840000000, "date" : "$(d 27)", "items" : 214, "kind" : "trashed" },
    { "area" : "Trash", "bytes" : 1910000000, "date" : "$(d 26)", "items" : 231, "kind" : "deleted" },
    { "area" : "Uninstaller", "bytes" : 640000000, "date" : "$(d 19)", "items" : 9, "kind" : "trashed" },
    { "area" : "Privacy", "bytes" : 310000000, "date" : "$(d 12)", "items" : 18, "kind" : "trashed" },
    { "area" : "System Junk", "bytes" : 920000000, "date" : "$(d 6)", "items" : 132, "kind" : "trashed" },
    { "area" : "Duplicates", "bytes" : 450000000, "date" : "$(d 3)", "items" : 27, "kind" : "trashed" },
    { "area" : "Trash", "bytes" : 1380000000, "date" : "$(d 2)", "items" : 168, "kind" : "deleted" }
  ]
}
JSON
echo "✓ Demo home ready: $H"
