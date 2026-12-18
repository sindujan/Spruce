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

1. Double-click the downloaded DMG. A window opens with the Spruce icon and **Install Spruce** at the top.
2. Drag **Spruce** onto the **Applications** folder, following the arrow.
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

From version 1.1.0, Spruce updates itself:

1. Choose **Spruce → Check for Updates…**. If a new version exists, Spruce shows what's new.
2. Click **Install Update**. Nothing is downloaded before you do. When it has downloaded, click **Install and Relaunch**: Spruce quits, installs the new version in the same place and opens it again. (If you close that window instead, the update is installed the next time you quit Spruce.) Your history and settings are kept.

To have Spruce check by itself about once a day, turn on **Spruce → Check for Updates Automatically**. Spruce also asks about this once, on its second launch. It still installs nothing until you click **Install Update**.

Spruce can't update itself while it runs from the DMG, or from where it was downloaded before you moved it. If you try, it tells you to quit, move Spruce to Applications and open it from there. If Spruce is in a folder you can't change, macOS asks for an administrator's password to install the update.

**Spruce 1.0.0 and 1.0.1** can't update themselves. Download the latest DMG from the [Releases page](https://github.com/sindujan/Spruce/releases) once, drag Spruce to Applications and choose **Replace**, then open it as in [Open Spruce for the first time](#3-open-spruce-for-the-first-time): click **Open Anyway** in **System Settings → Privacy & Security**. After that, Spruce updates itself.

Until Spruce is notarized, each update turns Full Disk Access off for Spruce, even though the switch still looks on. Switch it off and on again in **System Settings → Privacy & Security → Full Disk Access**, then reopen Spruce.

## Uninstalling

**Easiest** (Spruce 1.1.1 and later): open the Spruce DMG and double-click **Uninstall Spruce**. It quits Spruce and moves the app, its history and its settings to the Trash, so you can still put them back until you empty the Trash. It leaves startup agents you switched off with Spruce where they are; see step 1 below to switch them back on. The first time you open it, macOS blocks it just as it blocked Spruce, because it isn't notarized yet: click **Open Anyway** in **System Settings → Privacy & Security**, as in [Open Spruce for the first time](#3-open-spruce-for-the-first-time). If your account isn't an administrator, it can't move Spruce out of Applications: it says so and moves only the history and settings, and you drag Spruce to the Trash in Finder.

**By hand:**

1. If you switched off startup agents in Spruce, switch them back on first (Performance → Background & Login Items), or later move their files from `~/Library/LaunchAgents/Disabled by Spruce` back to `~/Library/LaunchAgents`.
2. Quit Spruce. If its icon is in the menu bar, click it and choose **Quit**.
3. Drag **Spruce** from Applications to the Trash.
4. Optionally, also delete its history folder: `~/Library/Application Support/Spruce`.

## Problems?

Check the [open issues](https://github.com/sindujan/Spruce/issues), or open a new one with the bug form.
