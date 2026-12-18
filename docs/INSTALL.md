# Installing Spruce

Spruce is free and runs on **macOS 14 Sonoma or later**, on Apple silicon and Intel Macs.

## 1. Download

1. Go to the [latest release](https://github.com/sindujan/Spruce/releases/latest).
2. Under **Assets**, download **Spruce-x.y.z.dmg**, where x.y.z is the version.

Only download Spruce from this project's GitHub Releases page.

### Optional: check the download

Each release lists the DMG's SHA-256 checksum. It's on the release page, and in the `Spruce-x.y.z.dmg.sha256` file next to the DMG. To check that your download matches it, open **Terminal** and run:

```bash
cd ~/Downloads
shasum -a 256 Spruce-x.y.z.dmg
```

The long code it prints must match the one on the release page exactly. If you also downloaded the `.sha256` file, this does the comparison for you and should print `OK`:

```bash
shasum -a 256 -c Spruce-x.y.z.dmg.sha256
```

## 2. Install

1. Double-click the downloaded DMG.
2. Drag **Spruce** onto the **Applications** folder shortcut in the window that opens.
3. Eject the Spruce disk in Finder's sidebar.

## 3. Open Spruce for the first time

Spruce isn't **notarized** by Apple yet. Notarization is a check Apple runs for developers in its paid programme, and this free project isn't in it yet. So the first time you open it, macOS says it can't verify that Spruce is free of malware, and blocks it. You only need to allow it once.

### macOS 15 Sequoia and later

1. Open **Spruce** from Applications. When the warning appears, click **Done** (or **OK**).
2. Open **System Settings → Privacy & Security**.
3. Scroll down to **Security**. You'll see a message that Spruce was blocked. Click **Open Anyway**. The button is there for about an hour after the warning.
4. In the confirmation that follows, click **Open** (or **Open Anyway**), then enter your password or use Touch ID.

On these versions, right-clicking the app and choosing **Open** no longer gets past the warning. Use the steps above.

### macOS 14 Sonoma

Either follow the steps above, or **Control-click** (right-click) Spruce in Applications, choose **Open**, then click **Open** in the dialog.

### Advanced: Terminal alternative

If you've checked the download's checksum (step 1) and prefer Terminal, you can remove the download flag from Spruce alone:

```bash
xattr -dr com.apple.quarantine /Applications/Spruce.app
```

This skips Apple's download check for this app, so only do it for a copy you've verified. Never run it on a whole folder like Downloads. Don't change the "Allow applications from" setting in System Settings to make Spruce open.

## 4. Permissions (optional)

- **Full Disk Access** lets Spruce see your Trash, Mail downloads, Safari data and recent-items lists. Without it, Spruce still works, but those areas look empty, and it shows a banner with a shortcut.
  - **To grant it:** open **System Settings → Privacy & Security → Full Disk Access**, turn on **Spruce** (use **+** to add it if it isn't listed), then quit and reopen Spruce.
  - **To take it back:** switch it off in the same place.
- **Folder prompts:** the first time Spruce looks in Desktop, Documents, Downloads and similar folders, macOS asks you to allow it. Allow the ones you want Spruce to check.
- **Administrator password:** some maintenance tasks in Performance ask for it through macOS's own dialog. Spruce never sees it.

## Updating

1. Download the new DMG from the [Releases page](https://github.com/sindujan/Spruce/releases). In Spruce, **Help → Check for New Versions** takes you there.
2. Drag it to Applications and choose **Replace**. Your history and settings are kept.

Until Spruce is notarized, macOS may ask you to allow it again after an update, and you may need to switch Full Disk Access off and on again.

## Uninstalling

1. If you switched off startup agents in Spruce, switch them back on first (Performance → Background & Login Items), or later move their files from `~/Library/LaunchAgents/Disabled by Spruce` back to `~/Library/LaunchAgents`.
2. Quit Spruce. If its icon is in the menu bar, click it and choose **Quit**.
3. Drag **Spruce** from Applications to the Trash.
4. Optionally, also delete its history folder: `~/Library/Application Support/Spruce`.

## Problems?

Check the [open issues](https://github.com/sindujan/Spruce/issues), or open a new one with the bug form.
