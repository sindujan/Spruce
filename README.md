# Spruce

**A free, open-source checkup and cleaner app for your Mac.** It finds junk, leftovers, large files and suspicious startup items, shows you everything first, and moves only what you choose to the Trash.

[![Latest release](https://img.shields.io/github/v/release/sindujan/Spruce?sort=semver)](https://github.com/sindujan/Spruce/releases/latest)
[![License: MIT](https://img.shields.io/badge/license-MIT-green.svg)](LICENSE)
![macOS 14+](https://img.shields.io/badge/macOS-14%2B-blue.svg)
[![CI](https://github.com/sindujan/Spruce/actions/workflows/ci.yml/badge.svg)](https://github.com/sindujan/Spruce/actions/workflows/ci.yml)

Made by **Sindujan De Silva** · **Studio SinX**

![Spruce's Smart Care screen after a checkup: cards for System Junk, Trash, Malware Check, Memory, App Leftovers and Large Files, with a Run button](docs/screenshots/smart-care.webp)

---

## Features

| Area | Module | What it does |
|---|---|---|
| | **Dashboard** | Your Mac at a glance: health, live CPU, memory, disk and battery, what your last checkup found, and how much you've cleaned over time. |
| | **Smart Care** | One checkup across junk, Trash, startup items, app leftovers and large files. **Run** cleans the recommended junk after you confirm. |
| Cleanup | **System Junk** | User caches, logs, saved app state, developer caches (Xcode, npm, Gradle and others), Mail attachments, old installers in Downloads. |
| | **Trash Bins** | Lists what's in your Trash and permanently deletes only the items you tick, after you confirm. |
| Protection | **Malware Check** | Checks launch agents and daemons for warning signs: unsigned programs, hidden or temporary locations, known adware names, leftovers of deleted apps. This is a heuristic check, *not* an antivirus. |
| | **Privacy** | Browser history, caches and cookies (Safari, Chrome, Edge, Brave, Arc, Dia, Vivaldi, Firefox) and recent-items lists. Cookies and autofill are never pre-selected. |
| Speed | **Performance** | Maintenance tasks (flush DNS, reindex Spotlight, rebuild Launch Services and more), and switching your own startup agents on and off. |
| | **Monitor** | Live CPU, memory, disk and battery, and the apps using the most. Also in the menu bar. |
| Applications | **Uninstaller** | Removes an app together with its support files, caches, preferences and launch agents, and finds leftovers of apps you've already deleted. |
| Files | **Large & Old Files** | Files over 50 MB in your home folder, grouped by kind. Nothing is pre-selected. |
| | **Duplicates** | Identical files in Desktop, Documents, Downloads, Pictures, Movies and Music. The newest copy is always kept. |
| | **Space Lens** | Folder sizes as bars. Click to drill in. |

## Screenshots

<table>
  <tr>
    <td><img src="docs/screenshots/dashboard.webp" alt="Dashboard: Mac health, live disk, memory, CPU and battery, and what the last checkup found"></td>
    <td><img src="docs/screenshots/system-junk.webp" alt="System Junk: caches, logs, saved app state, developer junk and old installers, each with a size and a checkbox"></td>
  </tr>
  <tr>
    <td align="center">Dashboard</td>
    <td align="center">System Junk</td>
  </tr>
  <tr>
    <td><img src="docs/screenshots/malware-check.webp" alt="Malware Check: a startup item that runs a missing program from a hidden temporary folder, with Disable and Remove buttons"></td>
    <td><img src="docs/screenshots/duplicates.webp" alt="Duplicates: two files with two copies each, one copy of each selected for removal"></td>
  </tr>
  <tr>
    <td align="center">Malware Check</td>
    <td align="center">Duplicates</td>
  </tr>
</table>

The screenshots use a folder of made-up files in test mode (`scripts/make-demo-home.sh`), not anyone's real data.

## Safety first

Spruce deletes files, so it's built to be careful:

- **You see everything first.** Every module shows a checklist. Only items you tick are removed, and every removal asks for confirmation.
- **Everything goes to the Trash.** You can put things back until you empty the Trash. *Empty Trash* is the only permanent deletion, and it deletes only the items it listed.
- **Protected places are never touched:**
  - system folders and Apple's own apps;
  - your home folder and its main folders;
  - Keychains, iCloud Drive, Mail and Messages data;
  - other apps' private data.

  This holds even through shortcuts (symlinks) or differently capitalised names.
- **Nothing runs by itself.** Spruce never scans or cleans in the background.

## Privacy

Spruce works entirely on your Mac. It collects no personal data and has no analytics or tracking. Its only network connection is checking GitHub for a new version of Spruce, when you ask or after you turn on automatic checks. Read the full [Privacy Policy](PRIVACY.md).

## Download and install

1. Download **Spruce-x.y.z.dmg** from the [latest release](https://github.com/sindujan/Spruce/releases/latest).
2. Open it and drag **Spruce** to **Applications**.
3. Open Spruce. The first time, macOS blocks it because it isn't notarized by Apple yet. Go to **System Settings → Privacy & Security**, scroll down and click **Open Anyway**.

Step-by-step instructions, including checking the download's checksum: **[Installation guide](docs/INSTALL.md)**.

**Requirements:** macOS 14 Sonoma or later, on Apple silicon or Intel.

## Build from source

You need Swift 6.4: Xcode 27, or the matching Xcode Command Line Tools (`xcode-select --install`).

```bash
git clone https://github.com/sindujan/Spruce.git
cd Spruce
./scripts/test.sh          # run the tests
./scripts/build-app.sh     # → build/Spruce.app (universal, ad-hoc signed)
./scripts/build-dmg.sh     # → build/Spruce-<version>.dmg and its .sha256
```

`scripts/toolchain.sh` picks the right SDK for your setup. Only with the Command Line Tools on macOS 27 does it build against the macOS 26.5 SDK, because the macOS 27 SDK's `@State` macro needs full Xcode.

### Test mode

Never try cleanups on your real files while developing. Test mode makes Spruce treat a folder of fake junk as your home folder:

- every scan and removal stays inside that folder;
- installed apps and system-wide items are left out, and `launchctl` is never called;
- an orange banner shows it's on.

```bash
./scripts/make-test-home.sh ~/Desktop/spruce-testhome
open build/Spruce.app --args --home=$HOME/Desktop/spruce-testhome
```

"Move to Trash" in test mode still uses your real Trash, because that's how macOS trashing works.

Other developer flags:
- `--module=<name>` opens a module at launch;
- `--scan` starts its scan, which is read-only;
- `--screenshot` hides the test-mode banner. It works only together with `--home=`, so Spruce stays inside the test folder.

To retake the README screenshots, make a demo folder of realistic made-up files and open each module on it:

```bash
./scripts/make-demo-home.sh ~/Desktop/spruce-demohome
open build/Spruce.app --args --home=$HOME/Desktop/spruce-demohome --screenshot --module=smartCare --scan
```

## Versions and releases

Spruce follows [Semantic Versioning](https://semver.org): **MAJOR.MINOR.PATCH**.
- **Patch** (1.0.1): fixes.
- **Minor** (1.1.0): new features.
- **Major** (2.0.0): changes that drop support for something, such as an older macOS.

What changed in each version is in the [changelog](CHANGELOG.md). Every release on the [Releases page](https://github.com/sindujan/Spruce/releases) has a DMG and its SHA-256 checksum. To update, choose **Spruce → Check for Updates…** in Spruce 1.1.0 or later: it shows what's new and downloads the new version only when you click **Install Update**. Updates are signed, and Spruce refuses any that aren't. Spruce 1.0.x can't update itself, so download the latest version from the Releases page once.

Maintainers: the release steps are in [CONTRIBUTING.md](CONTRIBUTING.md#releases-maintainer).

## Contributing

Bug reports, ideas and pull requests are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md) and the [Code of Conduct](CODE_OF_CONDUCT.md). If you find a way Spruce could remove something it shouldn't, please report it privately, as described in [SECURITY.md](SECURITY.md).

## Disclaimer

Spruce is provided **"as is", without warranty of any kind** (see the [license](LICENSE)). It only removes what you select and confirm, and it moves things to the Trash first. Still, please:
- review what's selected before you clean;
- check your Trash before emptying it;
- keep a backup of your Mac, for example with Time Machine.

The Malware Check is a heuristic review of startup items, not a replacement for antivirus software.

## Contact

Questions, ideas or feedback? Email **Sindujan De Silva** at [sindujands@gmail.com](mailto:sindujands@gmail.com), or use **Help → Contact the Developer…** in Spruce.
For bugs, please [open an issue](https://github.com/sindujan/Spruce/issues) so others can follow along. Report security problems privately, as described in [SECURITY.md](SECURITY.md).

## License and credits

Copyright © 2026 **Studio SinX**. Developed by **Sindujan De Silva**.
Spruce is free and open-source software, released under the [MIT License](LICENSE). You may use, copy, modify and share it, as long as the copyright and license notice stay with it.

Spruce updates itself with [Sparkle](https://sparkle-project.org), which is also released under the MIT License. Its notice is in the app at `Spruce.app/Contents/Resources/Sparkle-LICENSE.txt`.

Mac and macOS are trademarks of Apple Inc., registered in the U.S. and other countries and regions. Spruce is an independent project. It is not affiliated with, sponsored by or endorsed by Apple Inc. or any other software maker.
